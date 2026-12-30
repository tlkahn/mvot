require "rexml/document"

class SkimNotesImporter
  # Color for variant readings annotations in Skim [r, g, b, a] where magenta is [1, 0, 1, 1]
  VARIANT_COLOR = [ 1.0, 0.0, 1.0, 1.0 ].freeze

  attr_reader :xml_path, :manuscript_id, :work_id, :dry_run, :stats

  def initialize(xml_path, manuscript_id:, work_id: nil, dry_run: false)
    @xml_path = File.expand_path(xml_path)
    @manuscript_id = manuscript_id
    @work_id = work_id
    @dry_run = dry_run
    @stats = {
      total_annotations: 0,
      variant_annotations: 0,
      processed: 0,
      created: 0,
      skipped: 0,
      errors: 0
    }
    @logs = []
  end

  def import!
    validate_prerequisites!
    parse_xml!
    print_summary
    @stats
  end

  private

  def log(message)
    @logs << message
    puts message
  end

  def validate_prerequisites!
    unless File.exist?(xml_path)
      raise "Error: XML file not found: #{xml_path}"
    end

    @manuscript = Manuscript.find_by(id: manuscript_id)
    unless @manuscript
      raise "Error: Manuscript with ID #{manuscript_id} not found"
    end

    @work = if work_id
      Work.find_by(id: work_id)
    else
      @manuscript.work
    end

    unless @work
      raise "Error: Work not found. Specify --work-id or ensure manuscript belongs to a work"
    end

    log "✓ Prerequisites check passed"
    log "  XML file: #{xml_path}"
    log "  Manuscript: #{@manuscript.title || "MS##{@manuscript.id}"} (ID: #{@manuscript.id})"
    log "  Work: #{@work.name} (ID: #{@work.id})"
    log "  Mode: #{dry_run ? 'DRY RUN (no changes will be saved)' : 'LIVE (will save to database)'}"
    log ""
  end

  def parse_xml!
    log "Parsing XML file..."

    xml_content = File.read(xml_path)
    doc = REXML::Document.new(xml_content)

    # Extract PDF path from metadata (injected by dump_skim_notes.rb)
    pdf_path_element = doc.elements["//plist/array/key[text()='_pdf_path']/following-sibling::string[1]"]
    @pdf_path = pdf_path_element&.text

    if @pdf_path
      log "✓ Found PDF path: #{@pdf_path}"
    else
      log "⚠ Warning: No PDF path metadata found in XML (use updated dump_skim_notes.rb)"
    end

    # Get all dict elements from the plist array
    dicts = doc.elements.to_a("//plist/array/dict")
    @stats[:total_annotations] = dicts.size

    log "Found #{dicts.size} total annotations"

    dicts.each_with_index do |dict, index|
      process_annotation(dict, index + 1)
    end
  end

  def process_annotation(dict, annotation_num)
    # Extract color array
    color = extract_color(dict)

    # Check if this is a variant reading annotation (magenta color)
    unless color == VARIANT_COLOR
      return # Skip non-variant annotations
    end

    @stats[:variant_annotations] += 1

    # Extract content
    contents = extract_string_value(dict, "contents")
    if contents.blank?
      log "  [#{annotation_num}] Skipping: empty contents"
      @stats[:skipped] += 1
      return
    end

    # Extract page index for reference
    page_index = extract_integer_value(dict, "pageIndex")

    # Extract bounds for PDF link
    bounds = extract_string_value(dict, "bounds")

    # Parse the contents
    frontmatter, editorial_notes, parse_error = parse_contents(contents)

    if parse_error
      log "  [#{annotation_num}] Error: #{parse_error}"
      @stats[:errors] += 1
      return
    end

    if frontmatter.blank?
      log "  [#{annotation_num}] Skipping: no frontmatter found"
      @stats[:skipped] += 1
      return
    end

    # Build reading attributes
    reading_attrs = build_reading_attributes(frontmatter, editorial_notes, page_index, bounds)

    if reading_attrs.nil?
      @stats[:skipped] += 1
      return
    end

    @stats[:processed] += 1

    # Create or update reading
    if dry_run
      print_reading_preview(reading_attrs, annotation_num)
    else
      create_reading(reading_attrs, annotation_num)
    end
  end

  def extract_color(dict)
    color_array = dict.elements["key[text()='color']/following-sibling::array[1]"]
    return nil unless color_array

    color_array.elements.to_a("real").map { |e| e.text.to_f }
  end

  def extract_string_value(dict, key)
    element = dict.elements["key[text()='#{key}']/following-sibling::string[1]"]
    element&.text
  end

  def extract_integer_value(dict, key)
    element = dict.elements["key[text()='#{key}']/following-sibling::integer[1]"]
    element&.text&.to_i
  end

  def parse_contents(contents)
    # Check if content starts with YAML frontmatter
    if contents.strip.start_with?("---")
      parts = contents.split(/^---\s*$/, 3)

      if parts.size >= 2
        # parts[0] is empty, parts[1] is frontmatter, parts[2] is body (if present)
        frontmatter_yaml = parts[1].strip
        editorial_notes = parts.size >= 3 ? parts[2].strip : ""

        # Parse YAML frontmatter
        # Auto-quote values to handle Sanskrit text with YAML reserved words like "na", "no", "yes"
        begin
          quoted_yaml = auto_quote_yaml_values(frontmatter_yaml)
          frontmatter = YAML.safe_load(quoted_yaml, permitted_classes: [], aliases: true)
          return [ frontmatter, editorial_notes, nil ]
        rescue => e
          return [ nil, nil, "YAML parsing error: #{e.message}" ]
        end
      end
    end

    [ nil, nil, nil ]
  end

  # Auto-quote YAML values to handle Sanskrit text with YAML reserved words
  # This handles cases like "kiṃ na vātmakabhāvena" where "na" would be parsed as boolean
  def auto_quote_yaml_values(yaml_text)
    yaml_text.lines.map do |line|
      # Match key: value pattern
      if line =~ /^(\s*)([a-z_]+):\s+(.+)$/
        indent = $1
        key = $2
        value = $3.strip

        # If value is not already quoted and not empty
        if value.present? && !value.start_with?('"', "'")
          # Quote the value and preserve newline
          "#{indent}#{key}: \"#{value}\"\n"
        else
          line
        end
      else
        line
      end
    end.join
  end

  def build_reading_attributes(frontmatter, editorial_notes, page_index, bounds)
    # Parse loc to get line number
    # Note: YAML may parse numeric-looking values like "1.10" as Float 1.1
    # We need to keep it as-is to handle this in find_line_by_loc
    loc = frontmatter["loc"]
    unless loc
      log "    Missing required field: loc"
      return nil
    end

    # Find line by loc
    line = find_line_by_loc(loc)

    unless line
      log "    Line not found for loc: #{loc}"
      return nil
    end

    # Extract required fields
    lemma_text = frontmatter["lemma"]
    reading_text = frontmatter["var"] || frontmatter["variant"] || frontmatter["reading"]

    unless lemma_text && reading_text
      log "    Missing required fields: lemma=#{lemma_text.inspect}, variant/reading=#{reading_text.inspect}"
      return nil
    end

    # Build attributes hash
    attrs = {
      manuscript_id: manuscript_id,
      line_id: line.id,
      lemma_text: lemma_text,
      reading_text: reading_text,
      folio_reference: frontmatter["folio"],
      editorial_notes: editorial_notes.presence,
      certainty: frontmatter["certainty"] || "certain",
      witness_type: frontmatter["witness_type"] || "primary"
    }

    # Add lemma_occurrence if specified
    if frontmatter["lemma_occurrence"]
      attrs[:lemma_occurrence] = frontmatter["lemma_occurrence"].to_i
    end

    # Build PDF link data if bounds available
    if @pdf_path && page_index
      point = parse_bounds_to_point(bounds)

      # Build Skim deep link URL
      skim_url = build_skim_url(@pdf_path, page_index, point)

      attrs[:pdf_link] = {
        "url" => skim_url,
        "page" => page_index,
        "point" => point
      }.compact
    end

    # Add any additional metadata to collation_data
    metadata = frontmatter.except("loc", "folio", "lemma", "var", "variant", "reading",
                                   "certainty", "witness_type", "lemma_occurrence")
    if metadata.present?
      attrs[:collation_data] = metadata
    end

    attrs
  end

  # Find line by loc value, handling both direct locus matches and computed anchor-based locus
  # loc format: "1.1", "1.10", "1.1a", "1.10cd", etc.
  # Note: YAML may parse "1.10" as Float 1.1, so we need to handle both strings and numbers
  def find_line_by_loc(loc)
    # Convert loc to string if it's a number (YAML may have parsed "1.10" as 1.1)
    loc_str = loc.to_s

    # Strategy 1: Check if loc is anchor format (e.g., "MVT 1.6–MVT 1.7 [1/2]")
    anchor_match = loc_str.match(/^(.+?)–(.+?)\s+\[(\d+)\/(\d+)\]$/)
    if anchor_match
      prev_anchor = anchor_match[1].strip
      next_anchor = anchor_match[2].strip
      gap_index = anchor_match[3].to_i

      # Find line with matching meta["anchor"] values
      line = @work.lines.find do |l|
        l.meta["anchor"] &&
          l.meta["anchor"]["prev"] == prev_anchor &&
          l.meta["anchor"]["next"] == next_anchor &&
          l.meta["anchor"]["gap_index"] == gap_index
      end

      return line if line
    end

    # Strategy 2: Parse loc as "chapter.verse[pada]" format
    # Match patterns like "1.1", "1.10", "1.1a", "1.10cd"
    # Also handle when YAML parsed "1.10" as Float 1.1
    parsed = parse_loc(loc)
    return nil unless parsed

    chapter = parsed[:chapter]
    verse = parsed[:verse]
    pada = parsed[:pada]

    # Find line by matching chapter.verse[pada] pattern in locus field
    # Locus format is typically "WORK_ABBREV chapter.verse[pada]" like "VBT 1.10" or "VBT 1.10c"
    line = @work.lines.find do |line|
      next unless line.locus

      # Extract chapter, verse, and pada from locus
      locus_parsed = parse_locus(line.locus)
      next unless locus_parsed

      # Match chapter, verse, and pada
      locus_parsed[:chapter] == chapter &&
        locus_parsed[:verse] == verse &&
        locus_parsed[:pada] == pada
    end

    # Strategy 3: If no line has exactly this pada, look at the lines of the verse:
    # first the half-verse that contains the pada (e.g. "1.7a" in "VBT 1.7ab"),
    # then the line of the whole verse (e.g. "1.7c" in "VBT 1.7")
    if line.nil? && pada.present?
      candidates = @work.lines.filter_map do |l|
        locus_parsed = parse_locus(l.locus)
        next unless locus_parsed && locus_parsed.values_at(:chapter, :verse) == [ chapter, verse ]

        [ l, locus_parsed[:pada] ]
      end

      line = (candidates.find { |_, own| own && (pada.chars - own.chars).empty? } ||
              candidates.find { |_, own| own.nil? } ||
              candidates.first)&.first
    end

    line
  end

  # Parse loc value (from YAML frontmatter) into chapter, verse, and optional pada
  # Handles both string ("1.10c") and numeric (1.1) formats
  # Returns: { chapter: 1, verse: 10, pada: "c" } or nil
  def parse_loc(loc)
    loc_str = loc.to_s

    # Pattern: chapter.verse[pada]
    # Examples: "1.1", "1.10", "1.1a", "1.10cd"
    match = loc_str.match(/^(\d+)\.(\d+)([a-d]{0,2})$/)
    return nil unless match

    {
      chapter: match[1].to_i,
      verse: match[2].to_i,
      pada: match[3].presence
    }
  end

  # Parse locus field (from database) into chapter, verse, and optional pada
  # Locus format: "WORK_ABBREV chapter.verse[pada]" like "VBT 1.10" or "VBT 1.10c"
  # Returns: { chapter: 1, verse: 10, pada: "c" } or nil
  def parse_locus(locus)
    return nil if locus.blank?

    # Pattern: any prefix, then chapter.verse[pada]
    # Examples: "VBT 1.1", "VBT 1.10", "VBT 1.1a", "VBT 1.10cd"
    match = locus.match(/(\d+)\.(\d+)([a-d]{0,2})$/)
    return nil unless match

    {
      chapter: match[1].to_i,
      verse: match[2].to_i,
      pada: match[3].presence
    }
  end

  # Parse bounds string like "{{449, 217}, {90, 56}}" to get the point [x, y+height]
  # Bounds format: {{x, y}, {width, height}}
  # For Skim links, we use x and y+height to position at the bottom of the annotation
  def parse_bounds_to_point(bounds)
    match = bounds.match(/\{\{([\d.]+),\s*([\d.]+)\},\s*\{([\d.]+),\s*([\d.]+)\}\}/)
    if match
      x = match[1].to_f
      y = match[2].to_f
      width = match[3].to_f
      height = match[4].to_f
      # Return [x, y + height]
      [ x, y + height ]
    else
      nil
    end
  end

  # Build Skim deep link URL with page and optional point coordinates
  # Format: skim:///path/to/file.pdf#page=N&point=X,Y
  def build_skim_url(pdf_path, page_index, point = nil)
    # Skim uses file:// URLs but with skim:// protocol
    url = "skim://#{pdf_path}"

    params = []

    # Skim page numbers are 1-based, but pageIndex from annotations is 0-based
    # Convert 0-based pageIndex to 1-based page number
    if page_index
      page_number = page_index + 1
      params << "page=#{page_number}"
    end

    if point && point.is_a?(Array) && point.size == 2
      # Skim expects point as comma-separated integers (no decimals)
      x = point[0].to_i
      y = point[1].to_i
      params << "point=#{x},#{y}"
    end

    url += "##{params.join('&')}" if params.any?
    url
  end

  def print_reading_preview(attrs, annotation_num)
    line = Line.find(attrs[:line_id])
    log "\n  [#{annotation_num}] Would create Reading:"
    log "    Line: #{attrs[:line_id]} (locus: #{line.locus})"
    log "    Lemma: #{attrs[:lemma_text]}"
    log "    Variant: #{attrs[:reading_text]}"
    log "    Folio: #{attrs[:folio_reference]}" if attrs[:folio_reference]
    log "    Certainty: #{attrs[:certainty]}"
    log "    Witness type: #{attrs[:witness_type]}"
    if attrs[:editorial_notes].present?
      preview = attrs[:editorial_notes][0..100]
      log "    Editorial notes (markdown): #{preview}..."
    end
    if attrs[:pdf_link].present?
      log "    Skim URL: #{attrs[:pdf_link]['url']}"
      log "    PDF page: #{attrs[:pdf_link]['page']}, coords: #{attrs[:pdf_link]['point']}"
    end
  end

  def create_reading(attrs, annotation_num)
    begin
      reading = Reading.create!(attrs)
      @stats[:created] += 1
      log "  [#{annotation_num}] ✓ Created Reading ##{reading.id}: #{reading.lemma_text} → #{reading.reading_text}"
    rescue => e
      @stats[:errors] += 1
      log "  [#{annotation_num}] ✗ Error: #{e.message}"
      log "      #{e.backtrace.first}" if ENV["DEBUG"]
    end
  end

  def print_summary
    log "\n" + "=" * 60
    log "Import Summary"
    log "=" * 60
    log "Total annotations: #{@stats[:total_annotations]}"
    log "Variant annotations (magenta): #{@stats[:variant_annotations]}"
    log "Processed: #{@stats[:processed]}"

    if dry_run
      log "Would create: #{@stats[:processed]}"
    else
      log "Created: #{@stats[:created]}"
    end

    log "Errors: #{@stats[:errors]}"
    log "Skipped: #{@stats[:skipped]}"
    log "=" * 60
  end
end
