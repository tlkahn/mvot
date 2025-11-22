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

require "optparse"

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
