class MarkdownImporter
  class ImportError < StandardError; end

  NO_SERVICE = "the transliteration service does not answer. Start mvot or lib/transliteration_api/start.sh, then try again."

  attr_reader :markdown_text, :logs

  # Placeholders for LaTeX delimiters that CommonMarker would escape
  # Using Unicode private use area characters that won't appear in normal text
  LATEX_PLACEHOLDERS = {
    "\\[" => "\uE000LATEXDISPLAYOPEN\uE000",
    "\\]" => "\uE001LATEXDISPLAYCLOSE\uE001",
    "\\(" => "\uE002LATEXINLINEOPEN\uE002",
    "\\)" => "\uE003LATEXINLINECLOSE\uE003"
  }.freeze

  def initialize(markdown_text, transliteration_service: nil)
    @markdown_text = markdown_text
    @logs = []
    @transliteration_service = transliteration_service || TransliterationService.new
  end

  def run(dry_run: false)
    @logs = []
    items = parse_markdown
    log_info "Parsed #{items.count} items from markdown"

    if items.empty?
      log_warn "No items found in markdown"
      return { total_lines: 0, works_count: 0, preview: [], warnings: warnings, logs: @logs }
    end

    attach_anchors!(items)

    by_work = items.group_by { |item| item[:work_name] }
    log_info "Grouped into #{by_work.keys.count} works: #{by_work.keys.join(', ')}"

    problem = transliterate_items(items)

    result = if dry_run
      log_warn "The import would stop: #{problem}" if problem
      by_work.each { |work_name, verses| compare_with_mvot(find_work(work_name), verses) } unless problem
      preview_items(by_work)
    else
      raise ImportError, "Nothing was imported: #{problem}" if problem

      import_to_database(by_work)
    end

    result.merge(warnings: warnings, logs: @logs)
  end

  private

  def warnings = @logs.select { |log| log[:level] == :warn }.pluck(:message)

  def log_info(message)
    @logs << { level: :info, message: message }
    Rails.logger.info message
  end

  # Protect LaTeX delimiters from CommonMarker escaping
  def protect_latex_delimiters(text)
    result = text.dup
    LATEX_PLACEHOLDERS.each do |delimiter, placeholder|
      result = result.gsub(delimiter, placeholder)
    end
    result
  end

  # Restore LaTeX delimiters after CommonMarker processing
  def restore_latex_delimiters(text)
    result = text.dup
    LATEX_PLACEHOLDERS.each do |delimiter, placeholder|
      result = result.gsub(placeholder, delimiter)
    end
    result
  end

  def log_warn(message)
    @logs << { level: :warn, message: message }
    Rails.logger.warn message
  end

  def log_commentary_info(locus)
    # Extract commentary info for logging
    if locus.match?(/C\s+([^:]+):(\d+)$/)
      match = locus.match(/C\s+([^:]+):(\d+)$/)
      root_ref = match[1]
      index = match[2]
      log_info "Found commentary: #{locus} (refers to root #{root_ref.split.first.sub('C', '')} #{root_ref}, index #{index})"
    end
  end

  # Concatenate multi-line verses into single lines
  # A verse that spans multiple lines ending with "// locus" should be joined
  def concatenate_verse_lines(text)
    # Ensure input text is UTF-8 encoded
    text = text.dup.force_encoding("UTF-8") unless text.encoding == Encoding::UTF_8

    lines = text.split("\n")
    result = []
    buffer = []

    lines.each do |line|
      # Check if this line ends with a locus marker (// followed by reference)
      if line.strip.match?(/\/\/\s+\S+/)
        # This line has a locus marker - concatenate buffer with this line
        buffer << line
        result << join_verse_lines(buffer)
        result << "" # Add blank line after each verse to separate paragraphs
        buffer = []
      elsif line.strip.empty? || line.strip.start_with?("#")
        # Empty line or header - flush buffer and add as-is
        result << join_verse_lines(buffer) unless buffer.empty?
        buffer = []
        result << line
      else
        # Regular line - add to buffer
        buffer << line.strip
      end
    end

    # Flush any remaining buffer
    unless buffer.empty?
      result << join_verse_lines(buffer)
      result << "" # Add blank line after flushed buffer
    end

    # Ensure result is UTF-8 encoded
    result.join("\n").force_encoding("UTF-8")
  end

  # Join verse lines with appropriate separator
  # If lines already end with /, just use space; otherwise use " / " as separator
  def join_verse_lines(lines)
    return "" if lines.empty?

    lines.map.with_index do |line, index|
      # For all lines except the last, check if they end with /
      if index < lines.length - 1
        line.end_with?("/") ? "#{line} " : "#{line} / "
      else
        line
      end
    end.join.strip
  end

  def parse_markdown
    items = []
    current_work = nil
    current_section = nil
    block_id = 0

    log_info "Parsing markdown with commonmarker"

    # Preprocess: protect LaTeX delimiters from CommonMarker escaping
    protected_text = protect_latex_delimiters(@markdown_text)

    # Preprocess: concatenate multi-line verses before parsing
    preprocessed_text = concatenate_verse_lines(protected_text)

    # Parse markdown into AST
    doc = Commonmarker.parse(preprocessed_text, options: { parse: { smart: true } })

    # Walk through the document tree
    doc.walk do |node|
      case node.type
      when :heading
        header_text = extract_text(node).strip

        case node.header_level
        when 1
          # Top-level header: # Work Name
          current_work = header_text
          current_section = nil
          block_id += 1
          log_info "Found work title: #{current_work}"

        when 3
          # Section header: ### Section Title
          block_id += 1
          current_section = header_text
          log_info "Found section: #{current_section} (work: #{current_work})"

          # Level 2 headers are ignored (can be used for other purposes)
        end

      when :paragraph
        next if current_work.nil?

        # Extract paragraph text
        text = extract_text(node).strip
        next if text.empty?

        # Skip YAML frontmatter markers
        next if text == "---"

        # Parse line with optional locus
        # Formats supported:
        #   "text // locus.reference" (standard)
        #   "text // VSpk 1.1" (root text)
        #   "text // VSpkC 1.1:2" (commentary with nested index)
        if text.include?("//")
          line_text, locus = text.split("//", 2).map(&:strip)
          log_commentary_info(locus) if locus&.match?(/:\d+$/)
        else
          line_text = text
          locus = nil
        end

        items << {
          work_name: current_work,
          section_title: current_section,
          text: line_text,
          locus: locus,
          block_id: block_id
        }
      end
    end

    log_info "Parsed #{items.count} items"
    items
  end

  # Helper method to extract text from a node and its children
  def extract_text(node)
    text = ""
    node.each do |child|
      case child.type
      when :text
        text += child.string_content
      when :code
        text += child.string_content
      when :softbreak, :linebreak
        text += " "
      when :emph, :strong
        # Recursively extract text from emphasis/strong nodes
        text += extract_text(child)
      end
    end
    # Restore LaTeX delimiters that were protected before parsing
    restore_latex_delimiters(text)
  end

  def attach_anchors!(items)
    # Group by block_id to process anchors within each section
    items.group_by { |item| item[:block_id] }.each do |_, block_items|
      gap_items = []
      prev_locus = nil

      block_items.each_with_index do |item, idx|
        if item[:locus].present?
          # Found a locus marker - process any accumulated gap
          if gap_items.any?
            next_locus = item[:locus]
            gap_items.each_with_index do |gap_item, gap_idx|
              gap_item[:anchor] = {
                prev: prev_locus,
                next: next_locus,
                gap_index: gap_idx + 1,
                gap_count: gap_items.length
              }
            end
            gap_items = []
          end
          prev_locus = item[:locus]
        else
          # No locus - add to gap
          gap_items << item
        end
      end

      # Handle trailing gap items (no next locus)
      if gap_items.any?
        gap_items.each_with_index do |gap_item, gap_idx|
          gap_item[:anchor] = {
            prev: prev_locus,
            next: nil,
            gap_index: gap_idx + 1,
            gap_count: gap_items.length
          }
        end
      end
    end
  end

  def preview_items(by_work)
    preview = []
    total_lines = 0

    by_work.each do |work_name, items|
      work_preview = { work_name: work_name, lines: [] }

      items.each_with_index do |item, idx|
        anchor_display = if item[:anchor]
          a = item[:anchor]
          "between #{a[:prev] || '∅'}–#{a[:next] || '∅'} [#{a[:gap_index]}/#{a[:gap_count]}]"
        else
          nil
        end

        work_preview[:lines] << {
          seq: idx + 1,
          section: item[:section_title],
          locus: item[:locus],
          anchor: anchor_display,
          text: item[:text],
          status: item[:status]
        }
        total_lines += 1
      end

      preview << work_preview
    end

    { preview: preview, total_lines: total_lines, works_count: by_work.keys.length }
  end

  def import_to_database(by_work)
    total_inserted = 0

    ActiveRecord::Base.transaction do
      by_work.each do |work_name, items|
        work = find_or_create_work(work_name)
        compare_with_mvot(work, items)
        place_new_verses(work, items)

        items.each_with_index do |item, idx|
          case item[:status]
          when "in mvot"
            fill_in_scripts(item[:verse], item[:scripts])
          when "new"
            create_verse(work, item, idx + 1)
            total_inserted += 1
          end
        end
      end
    end

    { total_lines: total_inserted, already_there: by_work.values.flatten.count { |item| item[:status] == "in mvot" }, works_count: by_work.size }
  end

  # Gives each item its status. A verse is already in mvot if its locus and its text are there.
  def compare_with_mvot(work, items)
    order = work ? work.lines.in_text_order.to_a : []
    find_verses(order, items)
    find_lines_without_locus(order, items)

    seen = Set.new
    items.each do |item|
      item[:status] = if item[:verse]
        "in mvot"
      elsif item[:other]
        log_warn "#{item[:locus]} is in mvot with another text, so this one is left out: #{item[:text].truncate(50).inspect}"
        "other text in mvot"
      elsif item[:locus].present? && !seen.add?([ item[:locus], item[:section_title], item[:scripts][:devanagari] ])
        "repeated"
      else
        "new"
      end
    end
  end

  # A verse of mvot that is not in the file, but has the locus of an item, is its `other`. Most likely it was corrected
  # in mvot, and adding the text of the file would make a second one. Another section can use the same loci.
  def find_verses(order, items)
    verses = order.group_by(&:locus)
    items = items.select { |item| item[:locus].present? }

    items.each do |item|
      same = verses.fetch(item[:locus], []).select { |verse| same_text?(verse, item[:scripts]) }
      item[:verse] = same.find { |verse| !other_section?(verse, item) } || same.first
    end

    found = items.pluck(:verse).to_set
    items.reject { |item| item[:verse] }.each do |item|
      item[:other] = verses.fetch(item[:locus], []).find { |verse| !found.include?(verse) && !other_section?(verse, item) }
    end
  end

  # Lines without a locus, such as "śrīdevy uvāca", repeat on purpose, so each one in mvot stands for one in the file.
  # It has to be between the same verses there, however many were added around it. If the file does not have both of
  # these verses, for example because it is one of several files of a work, the place that was stored decides.
  def find_lines_without_locus(order, items)
    place = {}
    items.each_with_index { |item, i| place[item[:verse] || item[:other]] ||= i }
    following = {}
    order.reverse.inject(nil) { |verse, line| line.locus.present? ? line : following[line] = verse }
    take = lambda do |line, range = items.each_index, &condition|
      found = range.find { |i| items[i][:locus].blank? && !items[i][:verse] && same_text?(line, items[i][:scripts]) && condition.(items[i], i) }
      items[found][:verse] = line if found
      found
    end

    left = []
    before = last = nil
    order.each do |line|
      if line.locus.present?
        before, last = line, place[line]
        next
      end

      after = following[line]
      if (before && !place[before]) || (after && !place[after])
        left << line
        next
      end

      range = (last ? last + 1 : 0)...(after ? place[after] : items.size)
      found = take.(line, range) { |item, _| before || after || same_section?(line, item) }
      found ? last = found : left << line
    end

    left = left.reject { |line| take.(line) { |item, _| same_place?(line, item) } }
    loci = items.each_with_index.select { |item, _| item[:locus].present? }.to_h { |item, i| [ item[:locus], i ] }
    left.each { |line| take.(line) { |item, i| still_around?(line, item, i, loci) } }
  end

  # New verses would go to the end of the work. Those that mvot has a later verse for go after the verse that is
  # before them in the file, or before the one that follows if they are the first.
  def place_new_verses(work, items)
    order = work.lines.in_text_order.to_a
    index = order.each_with_index.to_h
    neighbour = ->(item) { item && index[item[:verse] || item[:other]] }

    groups = items.reject { |item| item[:status] == "repeated" }.chunk { |item| item[:status] == "new" }.to_a
    runs = groups.each_with_index.filter_map do |(new, run), i|
      next unless new

      before = neighbour.(groups[i - 1].last.last) if i.positive?
      after = before ? before + 1 : neighbour.(groups[i + 1]&.last&.first)
      [ run, (order[after - 1] if after.positive?), order[after] ] if after && order[after]
    end
    return if runs.map { |run| spread(*run) }.all?

    # Each import between the same two verses makes the gap smaller, until there are no numbers left in it.
    order.each.with_index(1) { |verse, number| verse.update_columns(position: number) }
    runs.each { |run| spread(*run) }
  end

  # Spreads new verses evenly between two others. Returns whether each one got a number of its own.
  def spread(run, before, after)
    upper = after.text_position.to_f
    lower = before ? before.text_position.to_f : upper - 1
    run.each.with_index(1) { |item, step| item[:position] = lower + (upper - lower) * step / (run.size + 1) }
    [ lower, *run.pluck(:position), upper ].each_cons(2).all? { |one, next_one| one < next_one }
  end

  def same_text?(verse, scripts)
    verse.raw_line == scripts[:devanagari] || (verse.iast.present? && verse.iast == scripts[:iast])
  end

  def same_section?(verse, item) = verse.meta["section"].presence == item[:section_title].presence

  def other_section?(verse, item) = verse.meta["section"].present? && item[:section_title].present? && !same_section?(verse, item)

  # Whether a line without a locus was stored before or after the same locus as the item.
  # Where one of them has no locus around it, the section decides.
  def same_place?(line, item)
    anchor = line.meta["anchor"] or return false
    before = [ anchor["prev"], item[:anchor][:prev] ]
    after = [ anchor["next"], item[:anchor][:next] ]
    return same_section?(line, item) if before.zip(after).any? { |loci| loci.none?(&:present?) }

    [ before, after ].any? { |loci| loci.first.present? && loci.first == loci.last }
  end

  # Whether the loci that a line was stored between are still before and after the item, but further away
  def still_around?(line, item, i, loci)
    before, after = line.meta["anchor"]&.values_at("prev", "next")
    return false if (before.blank? && after.blank?) || !same_section?(line, item)

    (before.blank? || loci[before]&.<(i)) && (after.blank? || loci[after]&.>(i))
  end

  def create_verse(work, item, seq)
    meta = { section: item[:section_title], seq: seq, script: item[:scripts][:script] }
    meta[:anchor] = item[:anchor] if item[:anchor].present?

    work.lines.new(
      locus: item[:locus],
      raw_line: item[:scripts][:devanagari],
      iast: item[:scripts][:iast],
      sharada: item[:scripts][:sharada],
      position: item[:position],
      meta: meta
    ).tap { |verse| verse.skip_iast_sync = true }.save!
  end

  def fill_in_scripts(verse, scripts)
    missing = scripts.slice(:iast, :sharada).select { |field, _| verse[field].blank? }
    verse.update_columns(missing) if missing.any?
  end

  def find_work(work_name) = Work.find_by(slug: work_name.parameterize)

  def find_or_create_work(work_name)
    slug = work_name.parameterize
    Work.find_or_create_by!(slug: slug) do |work|
      work.name = work_name
    end
  end

  # Adds the text in all scripts to each item, before anything is saved.
  # Returns what went wrong, or nil. An import with some scripts missing would save wrong verses.
  def transliterate_items(items)
    return NO_SERVICE unless @transliteration_service.healthy?

    items.each do |item|
      item[:scripts] = scripts_of(item[:text])
    rescue TransliterationService::TransliterationError => e
      return "#{[ item[:locus].presence, item[:text].truncate(50).inspect ].compact.join(" ")} could not be transliterated (#{e.message})"
    end
    nil
  end

  def scripts_of(text)
    script = @transliteration_service.detect_script(text)
    log_info "Detected script: #{script} for text: #{text.truncate(50)}"

    # Verses are edited in IAST. A text in a romanization becomes that, so the other scripts are made from it too.
    source = romanization_script?(script) ? "IAST" : script
    devanagari = source == "Devanagari" ? text : transliterate(text, from: source, to: "Devanagari")

    if source == "IAST"
      { script: script, devanagari: devanagari, iast: text, sharada: transliterate(text, from: "IAST", to: "Sharada") }
    else
      { script: script, devanagari: devanagari, iast: transliterate(devanagari, from: "Devanagari", to: "IAST"),
        sharada: transliterate(devanagari, from: "Devanagari", to: "Sharada") }
    end
  end

  def transliterate(text, from:, to:)
    @transliteration_service.transliterate(text, from: from, to: to).presence ||
      raise(TransliterationService::TransliterationError, "no answer in #{to}")
  end

  # Check if the detected script is a romanization scheme
  def romanization_script?(script)
    %w[IAST ISO HK ITRANS SLP1 Velthuis WX].include?(script)
  end
end
