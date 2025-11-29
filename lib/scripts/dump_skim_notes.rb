#!/usr/bin/env ruby
# Dump Skim.app notes from PDF to XML format
# Usage: bin/rails runner lib/scripts/dump_skim_notes.rb [pdf_path] [output_path]
#
# Arguments:
#   pdf_path: Path to the PDF file with Skim notes (required)
#   output_path: Path for output XML file (optional, defaults to tmp/skim_notes/[pdf_basename].xml)
#
# Examples:
#   bin/rails runner lib/scripts/dump_skim_notes.rb /path/to/manuscript.pdf
#   bin/rails runner lib/scripts/dump_skim_notes.rb /path/to/manuscript.pdf tmp/custom_output.xml

require "fileutils"
require "open3"

class SkimNotesDumper
  attr_reader :pdf_path, :output_path

  def initialize(pdf_path, output_path = nil)
    @pdf_path = File.expand_path(pdf_path)
    @output_path = output_path ? File.expand_path(output_path) : default_output_path
  end

  def dump!
    validate_prerequisites!
    validate_pdf_exists!
    create_output_directory!
    extract_notes!
    puts "\n✓ Successfully dumped Skim notes to: #{output_path}"
  end

  private

  def validate_prerequisites!
    # Check if skimnotes command exists
    stdout, stderr, status = Open3.capture3("which skimnotes")
    unless status.success?
      raise "Error: 'skimnotes' command not found. Please install Skim.app command-line tools."
    end

    # Check if plutil command exists (should be available on macOS by default)
    stdout, stderr, status = Open3.capture3("which plutil")
    unless status.success?
      raise "Error: 'plutil' command not found. This script requires macOS."
    end

    puts "✓ Prerequisites check passed"
  end

  def validate_pdf_exists!
    unless File.exist?(pdf_path)
      raise "Error: PDF file not found: #{pdf_path}"
    end
    puts "✓ PDF file found: #{pdf_path}"
  end

  def create_output_directory!
    output_dir = File.dirname(output_path)
    FileUtils.mkdir_p(output_dir)
    puts "✓ Output directory ready: #{output_dir}"
  end

  def extract_notes!
    puts "\nExtracting Skim notes..."

    # Skim stores annotations in a separate .skim file (which is a binary plist)
    skim_file = pdf_path.sub(/\.pdf$/i, ".skim")

    # Also try Unicode-normalized variants (macOS uses NFD, but files might be NFC)
    skim_file_nfc = skim_file.unicode_normalize(:nfc)
    skim_file_nfd = skim_file.unicode_normalize(:nfd)

    found_skim_file = find_skim_file_with_retry([ skim_file, skim_file_nfc, skim_file_nfd ])

    # First, try to find the .skim sidecar file
    if found_skim_file
      puts "✓ Found .skim file: #{found_skim_file}"
      convert_skim_file_to_xml(found_skim_file)
    else
      # Fall back to trying skimnotes command (for embedded annotations)
      puts "No .skim file found at: #{skim_file}"
      puts "Trying skimnotes command for embedded annotations..."
      extract_notes_with_skimnotes
    end
  end

  def find_skim_file_with_retry(paths, max_retries: 3, delay: 1)
    max_retries.times do |attempt|
      found = paths.find { |f| File.exist?(f) }
      return found if found

      if attempt < max_retries - 1
        puts "Waiting for .skim file... (attempt #{attempt + 1}/#{max_retries})"
        sleep(delay)
      end
    end
    nil
  end

  def convert_skim_file_to_xml(skim_file)
    # Convert .skim file (binary plist) to XML format using plutil
    plutil_stdout, plutil_stderr, plutil_status = Open3.capture3(
      "plutil", "-convert", "xml1", "-o", "-", skim_file
    )

    unless plutil_status.success?
      raise "Error converting .skim file to XML: #{plutil_stderr}"
    end

    # Inject PDF path metadata into the XML
    xml_with_metadata = inject_pdf_metadata(plutil_stdout)

    # Write the XML output to file
    File.write(output_path, xml_with_metadata)

    # Count annotations
    annotation_count = plutil_stdout.scan(/<dict>/).size
    puts "✓ Extracted #{annotation_count} annotation(s) and converted to XML"
  end

  def extract_notes_with_skimnotes
    # Step 1: Get notes in plist format
    skim_stdout, skim_stderr, skim_status = Open3.capture3(
      "skimnotes", "get", "-format", "plist", pdf_path
    )

    unless skim_status.success?
      raise "Error extracting notes with skimnotes: #{skim_stderr}"
    end

    if skim_stdout.strip.empty?
      puts "Warning: No notes found in PDF or PDF doesn't have Skim annotations"
      # Create an empty plist file
      File.write(output_path, generate_empty_plist)
      return
    end

    # Step 2: Convert plist to XML format using plutil
    plutil_stdout, plutil_stderr, plutil_status = Open3.capture3(
      "plutil", "-convert", "xml1", "-o", "-", "-",
      stdin_data: skim_stdout
    )

    unless plutil_status.success?
      raise "Error converting plist to XML: #{plutil_stderr}"
    end

    # Inject PDF path metadata into the XML
    xml_with_metadata = inject_pdf_metadata(plutil_stdout)

    # Write the XML output to file
    File.write(output_path, xml_with_metadata)
    puts "✓ Notes extracted and converted to XML"
  end

  def inject_pdf_metadata(xml_content)
    # Parse the XML and inject PDF path as a custom metadata element
    # Insert after the opening <array> tag
    xml_content.sub(/<array>/) do |match|
      <<~XML.chomp
        <array>
        	<!-- Metadata: PDF source path -->
        	<key>_pdf_path</key>
        	<string>#{pdf_path}</string>
      XML
    end
  end

  def default_output_path
    pdf_basename = File.basename(pdf_path, ".*")
    Rails.root.join("tmp", "skim_notes", "#{pdf_basename}.xml").to_s
  end

  def generate_empty_plist
    <<~XML
      <?xml version="1.0" encoding="UTF-8"?>
      <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
      <plist version="1.0">
      <array>
      </array>
      </plist>
    XML
  end
end

# Main execution
if __FILE__ == $PROGRAM_NAME || caller.last&.include?("runner")
  if ARGV.empty?
    puts "Usage: bin/rails runner lib/scripts/dump_skim_notes.rb [pdf_path] [output_path]"
    puts ""
    puts "Arguments:"
    puts "  pdf_path    - Path to PDF file with Skim notes (required)"
    puts "  output_path - Path for output XML file (optional)"
    puts ""
    puts "Examples:"
    puts "  bin/rails runner lib/scripts/dump_skim_notes.rb /path/to/manuscript.pdf"
    puts "  bin/rails runner lib/scripts/dump_skim_notes.rb /path/to/manuscript.pdf tmp/notes.xml"
    exit 1
  end

  pdf_path = ARGV[0]
  output_path = ARGV[1]

  begin
    dumper = SkimNotesDumper.new(pdf_path, output_path)
    dumper.dump!
  rescue => e
    puts "\n✗ Error: #{e.message}"
    exit 1
  end
end
