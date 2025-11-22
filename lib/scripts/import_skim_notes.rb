#!/usr/bin/env ruby
# Import Skim.app notes from XML dump into database as Reading records
# Usage: bin/rails runner lib/scripts/import_skim_notes.rb [xml_path] --manuscript-id=ID [--work-id=ID] [--dry-run]
#
# Arguments:
#   xml_path: Path to the XML file with Skim notes (required)
#   --manuscript-id: ID of the manuscript to associate readings with (required)
#   --work-id: ID of the work to look up lines from (optional, uses manuscript's work if not specified)
#   --dry-run: Test run without writing to database (optional)
#
# Examples:
#   bin/rails runner lib/scripts/import_skim_notes.rb tmp/skim_notes/manuscript.xml --manuscript-id=1 --dry-run
#   bin/rails runner lib/scripts/import_skim_notes.rb tmp/skim_notes/manuscript.xml --manuscript-id=1 --work-id=2

require "rexml/document"
require "optparse"

class SkimNotesImporter
  # Color for variant readings annotations in Skim [r, g, b, a] where magenta is [1, 0, 1, 1]
  VARIANT_COLOR = [ 1.0, 0.0, 1.0, 1.0 ].freeze

  attr_reader :xml_path, :manuscript_id, :work_id, :dry_run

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
  end

  def import!
    validate_prerequisites!
    parse_xml!
    print_summary
  end

  private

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

    puts "✓ Prerequisites check passed"
    puts "  XML file: #{xml_path}"
    puts "  Manuscript: #{@manuscript.title || "MS##{@manuscript.id}"} (ID: #{@manuscript.id})"
    puts "  Work: #{@work.name} (ID: #{@work.id})"
    puts "  Mode: #{dry_run ? 'DRY RUN (no changes will be saved)' : 'LIVE (will save to database)'}"
    puts ""
  end

  def parse_xml!
    puts "Parsing XML file..."

    xml_content = File.read(xml_path)
    doc = REXML::Document.new(xml_content)

    # Extract PDF path from metadata (injected by dump_skim_notes.rb)
    pdf_path_element = doc.elements["//plist/array/key[text()='_pdf_path']/following-sibling::string[1]"]
    @pdf_path = pdf_path_element&.text

    if @pdf_path
      puts "✓ Found PDF path: #{@pdf_path}"
    else
      puts "⚠ Warning: No PDF path metadata found in XML (use updated dump_skim_notes.rb)"
    end

    # Get all dict elements from the plist array
    dicts = doc.elements.to_a("//plist/array/dict")
    @stats[:total_annotations] = dicts.size

    puts "Found #{dicts.size} total annotations"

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
      puts "  [#{annotation_num}] Skipping: empty contents"
      @stats[:skipped] += 1
      return
    end

    # Extract page index for reference
    page_index = extract_integer_value(dict, "pageIndex")

    # Extract bounds for PDF link
    bounds = extract_string_value(dict, "bounds")

    # Parse the contents
    frontmatter, editorial_notes = parse_contents(contents)

    if frontmatter.blank?
      puts "  [#{annotation_num}] Skipping: no frontmatter found"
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

      if parts.size >= 3
        # parts[0] is empty, parts[1] is frontmatter, parts[2] is body
        frontmatter_yaml = parts[1].strip
        editorial_notes = parts[2].strip

        # Parse YAML frontmatter
        begin
          frontmatter = YAML.safe_load(frontmatter_yaml)
          return [ frontmatter, editorial_notes ]
        rescue => e
          puts "    Error parsing YAML: #{e.message}"
          return [ nil, nil ]
        end
      end
    end

    [ nil, nil ]
  end

  def build_reading_attributes(frontmatter, editorial_notes, page_index, bounds)
    # Parse loc to get line number
    loc = frontmatter["loc"]
    unless loc
      puts "    Missing required field: loc"
      return nil
    end

    # Find line by loc
    line = find_line_by_loc(loc)

    unless line
      puts "    Line not found for loc: #{loc}"
      return nil
    end

    # Extract required fields
    lemma_text = frontmatter["lemma"]
    reading_text = frontmatter["var"] || frontmatter["variant"] || frontmatter["reading"]

    unless lemma_text && reading_text
      puts "    Missing required fields: lemma=#{lemma_text.inspect}, variant/reading=#{reading_text.inspect}"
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
  def find_line_by_loc(loc)
    # Strategy 1: Try exact locus match
    line = @work.lines.find_by(locus: loc)
    return line if line

    # Strategy 2: Check if loc matches computed anchor format (e.g., "MVT 1.6–MVT 1.7 [1/2]")
    # Parse the anchor format to extract prev, next, and gap_index
    anchor_match = loc.match(/^(.+?)–(.+?)\s+\[(\d+)\/(\d+)\]$/)
    if anchor_match
      prev_anchor = anchor_match[1].strip
      next_anchor = anchor_match[2].strip
      gap_index = anchor_match[3].to_i

      # Find line with matching meta["anchor"] values
      line = @work.lines.find do |l|
        l.locus.nil? &&
          l.meta["anchor"] &&
          l.meta["anchor"]["prev"] == prev_anchor &&
          l.meta["anchor"]["next"] == next_anchor &&
          l.meta["anchor"]["gap_index"] == gap_index
      end

      return line if line
    end

    # Strategy 3: Parse line number and try fuzzy matching
    line_number = parse_line_number(loc)
    if line_number
      # Try to find by line number in locus
      line = @work.lines.find do |l|
        parse_line_number_from_locus(l.locus) == line_number
      end
      return line if line

      # For anchor-based lines, check if the prev or next references contain the line number
      line = @work.lines.find do |l|
        l.locus.nil? &&
          l.meta["anchor"] &&
          (parse_line_number_from_anchor(l.meta["anchor"]["prev"]) == line_number ||
           parse_line_number_from_anchor(l.meta["anchor"]["next"]) == line_number)
      end
      return line if line
    end

    nil
  end

  # Parse line number from loc format like "1.1c" -> 1, "2.3cd" -> 3
  def parse_line_number(loc)
    match = loc.match(/\.(\d+)[a-d]*$/)
    match ? match[1].to_i : nil
  end

  # Parse line number from a locus field (may have different format)
  def parse_line_number_from_locus(locus)
    return nil if locus.blank?
    match = locus.match(/\.(\d+)[a-d]*$/)
    match ? match[1].to_i : nil
  end

  # Parse line number from an anchor reference like "MVT 1.7" -> 7
  def parse_line_number_from_anchor(anchor)
    return nil if anchor.blank?
    match = anchor.match(/\.(\d+)$/)
    match ? match[1].to_i : nil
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
    puts "\n  [#{annotation_num}] Would create Reading:"
    puts "    Line: #{attrs[:line_id]} (locus: #{line.locus})"
    puts "    Lemma: #{attrs[:lemma_text]}"
    puts "    Variant: #{attrs[:reading_text]}"
    puts "    Folio: #{attrs[:folio_reference]}" if attrs[:folio_reference]
    puts "    Certainty: #{attrs[:certainty]}"
    puts "    Witness type: #{attrs[:witness_type]}"
    if attrs[:editorial_notes].present?
      preview = attrs[:editorial_notes][0..100]
      puts "    Editorial notes (markdown): #{preview}..."
    end
    if attrs[:pdf_link].present?
      puts "    Skim URL: #{attrs[:pdf_link]['url']}"
      puts "    PDF page: #{attrs[:pdf_link]['page']}, coords: #{attrs[:pdf_link]['point']}"
    end
  end

  def create_reading(attrs, annotation_num)
    begin
      reading = Reading.create!(attrs)
      @stats[:created] += 1
      puts "  [#{annotation_num}] ✓ Created Reading ##{reading.id}: #{reading.lemma_text} → #{reading.reading_text}"
    rescue => e
      @stats[:errors] += 1
      puts "  [#{annotation_num}] ✗ Error: #{e.message}"
      puts "      #{e.backtrace.first}" if ENV["DEBUG"]
    end
  end

  def print_summary
    puts "\n" + "=" * 60
    puts "Import Summary"
    puts "=" * 60
    puts "Total annotations: #{@stats[:total_annotations]}"
    puts "Variant annotations (magenta): #{@stats[:variant_annotations]}"
    puts "Processed: #{@stats[:processed]}"

    if dry_run
      puts "Would create: #{@stats[:processed]}"
    else
      puts "Created: #{@stats[:created]}"
      puts "Errors: #{@stats[:errors]}"
    end

    puts "Skipped: #{@stats[:skipped]}"
    puts "=" * 60
  end
end

# Main execution
if __FILE__ == $PROGRAM_NAME || caller.last&.include?("runner")
  options = { dry_run: false }

  parser = OptionParser.new do |opts|
    opts.banner = "Usage: bin/rails runner lib/scripts/import_skim_notes.rb [xml_path] [options]"

    opts.on("--manuscript-id=ID", Integer, "Manuscript ID (required)") do |id|
      options[:manuscript_id] = id
    end

    opts.on("--work-id=ID", Integer, "Work ID (optional)") do |id|
      options[:work_id] = id
    end

    opts.on("--dry-run", "Test run without writing to database") do
      options[:dry_run] = true
    end

    opts.on("-h", "--help", "Show this help message") do
      puts opts
      puts ""
      puts "Examples:"
      puts "  bin/rails runner lib/scripts/import_skim_notes.rb tmp/notes.xml --manuscript-id=1 --dry-run"
      puts "  bin/rails runner lib/scripts/import_skim_notes.rb tmp/notes.xml --manuscript-id=1 --work-id=2"
      exit
    end
  end

  begin
    parser.parse!
  rescue OptionParser::InvalidOption, OptionParser::MissingArgument => e
    puts "Error: #{e.message}"
    puts parser
    exit 1
  end

  if ARGV.empty?
    puts "Error: XML path is required"
    puts parser
    exit 1
  end

  unless options[:manuscript_id]
    puts "Error: --manuscript-id is required"
    puts parser
    exit 1
  end

  xml_path = ARGV[0]

  begin
    importer = SkimNotesImporter.new(
      xml_path,
      manuscript_id: options[:manuscript_id],
      work_id: options[:work_id],
      dry_run: options[:dry_run]
    )
    importer.import!
  rescue => e
    puts "\n✗ Error: #{e.message}"
    puts e.backtrace.join("\n") if ENV["DEBUG"]
    exit 1
  end
end
