class MarkdownImporter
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
    items = parse_markdown
    log_info "Parsed #{items.count} items from markdown"

    if items.empty?
      log_warn "No items found in markdown"
      return { total_lines: 0, works_count: 0, preview: [], logs: @logs }
    end

    attach_anchors!(items)

    by_work = items.group_by { |item| item[:work_name] }
    log_info "Grouped into #{by_work.keys.count} works: #{by_work.keys.join(', ')}"

    result = if dry_run
      preview_items(by_work)
    else
      import_result = import_to_database(by_work)
      populate_missing_scripts!
      import_result
    end

    result.merge(logs: @logs)
  end

  private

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
          text: item[:text]
        }
        total_lines += 1
      end

      preview << work_preview
    end

    { preview: preview, total_lines: total_lines, works_count: by_work.keys.length }
  end

  def import_to_database(by_work)
    total_inserted = 0
    works_count = 0

    ActiveRecord::Base.transaction do
      by_work.each do |work_name, items|
        work = find_or_create_work(work_name)
        works_count += 1

        items.each_with_index do |item, idx|
          next if line_exists?(work, item[:locus], item[:text])

          # Process text with transliteration if needed
          processed = process_text_with_transliteration(item[:text])

          meta = {
            section: item[:section_title],
            seq: idx + 1,
            script: processed[:script]
          }
          meta[:anchor] = item[:anchor] if item[:anchor].present?

          work.lines.create!(
            locus: item[:locus],
            raw_line: processed[:devanagari],
            iast: processed[:iast],
            meta: meta
          )
          total_inserted += 1
        end
      end
    end

    { total_lines: total_inserted, works_count: works_count }
  end

  def find_or_create_work(work_name)
    slug = work_name.parameterize
    Work.find_or_create_by!(slug: slug) do |work|
      work.name = work_name
    end
  end

  def line_exists?(work, locus, text)
    work.lines.exists?(locus: locus, raw_line: text)
  end

  def process_text_with_transliteration(text)
    # Check if transliteration service is healthy
    unless @transliteration_service.healthy?
      log_warn "Transliteration service unavailable, using text as-is"
      return { devanagari: text, iast: nil, script: "Unknown" }
    end

    # Detect the script
    detected_script = @transliteration_service.detect_script(text)
    log_info "Detected script: #{detected_script} for text: #{text.truncate(50)}"

    # If it's NOT Devanagari, transliterate to Devanagari
    if detected_script != "Devanagari"
      devanagari = @transliteration_service.transliterate(text, from: detected_script, to: "Devanagari")

      # Only save to IAST field if the source was a romanization scheme
      iast_value = romanization_script?(detected_script) ? text : nil

      { devanagari: devanagari, iast: iast_value, script: detected_script }
    else
      # Already in Devanagari, use as-is
      { devanagari: text, iast: nil, script: detected_script }
    end
  rescue TransliterationService::TransliterationError => e
    log_warn "Transliteration failed: #{e.message}, using text as-is"
    { devanagari: text, iast: nil, script: "Unknown" }
  end

  # Check if the detected script is a romanization scheme
  def romanization_script?(script)
    %w[IAST ISO HK ITRANS SLP1 Velthuis WX].include?(script)
  end

  # Populate missing IAST and Sharada fields for newly imported lines
  def populate_missing_scripts!
    unless @transliteration_service.healthy?
      log_warn "Transliteration service unavailable, skipping script population"
      return
    end

    log_info "Starting script population for imported lines..."

    populate_script_field(:iast, "IAST")
    populate_script_field(:sharada, "Sharada")

    log_info "Script population complete"
  end

  def populate_script_field(field, target_script)
    column = Line.arel_table[field]
    lines_to_process = Line.where(column.eq(nil).or(column.eq("")))
    total = lines_to_process.count

    return if total.zero?

    log_info "Populating #{field} for #{total} lines..."
    processed = 0
    errors = 0

    lines_to_process.find_each do |line|
      begin
        transliterated = @transliteration_service.transliterate(
          line.raw_line,
          from: "Devanagari",
          to: target_script
        )
        line.update_column(field, transliterated)
        processed += 1
      rescue TransliterationService::TransliterationError => e
        errors += 1
        log_warn "Failed to transliterate line ##{line.id} to #{target_script}: #{e.message}"
      end
    end

    log_info "#{field.to_s.upcase} population: #{processed} successful, #{errors} errors"
  end
end
