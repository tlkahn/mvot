#!/usr/bin/env ruby
# Test script to verify commentary import functionality
# Run with: bin/rails runner doc/test_commentary_import.rb

require 'rails'

puts "=== Testing Commentary Import Functionality ==="
puts

# Read the sample markdown file
markdown_content = File.read(Rails.root.join("doc/sample_commentary_import.md"))

# Create a stub transliteration service for testing
class StubTransliterationService
  def healthy?
    false
  end
end

# Run the importer in dry-run mode
importer = MarkdownImporter.new(markdown_content, transliteration_service: StubTransliterationService.new)
result = importer.run(dry_run: true)

puts "Import Results:"
puts "  Total lines: #{result[:total_lines]}"
puts "  Works count: #{result[:works_count]}"
puts

puts "Preview of imported lines:"
result[:preview].each do |work|
  puts "\nWork: #{work[:work_name]}"
  work[:lines].each do |line|
    commentary_marker = line[:locus]&.include?(":") ? " [COMMENTARY]" : " [ROOT]"
    puts "  #{line[:seq]}. #{line[:locus]}#{commentary_marker}"
    puts "     Section: #{line[:section]}" if line[:section]
    puts "     Text: #{line[:text]}"
  end
end

puts "\n=== Testing Line Helper Methods ==="
puts

# Create some test lines to demonstrate helper methods
work = Work.find_or_create_by!(slug: "test-spandakarika") { |w| w.name = "Test Spandakārikā" }

root_line = work.lines.create!(
  locus: "VSpk 1.1",
  raw_line: "yasyonmeṣanimeṣābhyāṃ jagataḥ pralayodayau"
)

commentary_1 = work.lines.create!(
  locus: "VSpkC 1.1:1",
  raw_line: "śam upaśāntāśeṣopatāpaparamānandādvayamaya..."
)

commentary_2 = work.lines.create!(
  locus: "VSpkC 1.1:2",
  raw_line: "bahuvacanam anugrahadṛṣṭikaṭākṣitāśeṣānugrāhyābhedaprathanāya"
)

puts "Root Line: #{root_line.locus}"
puts "  commentary?: #{root_line.commentary?}"
puts "  chapter: #{root_line.chapter}"
puts "  work_abbreviation: #{root_line.work_abbreviation}"
puts "  verse_reference: #{root_line.verse_reference}"
puts

puts "Commentary 1: #{commentary_1.locus}"
puts "  commentary?: #{commentary_1.commentary?}"
puts "  root_locus: #{commentary_1.root_locus}"
puts "  commentary_index: #{commentary_1.commentary_index}"
puts "  chapter: #{commentary_1.chapter}"
puts "  work_abbreviation: #{commentary_1.work_abbreviation}"
puts "  verse_reference: #{commentary_1.verse_reference}"
puts

puts "Commentary 2: #{commentary_2.locus}"
puts "  commentary?: #{commentary_2.commentary?}"
puts "  root_locus: #{commentary_2.root_locus}"
puts "  commentary_index: #{commentary_2.commentary_index}"
puts

puts "=== Finding All Commentaries on VSpk 1.1 ==="
commentaries = work.lines.select { |line| line.root_locus == "VSpk 1.1" }
puts "Found #{commentaries.length} commentary lines:"
commentaries.each do |c|
  puts "  - #{c.locus}: #{c.raw_line.truncate(50)}"
end

# Cleanup
puts "\nCleaning up test data..."
work.destroy!

puts "\n=== All Tests Completed Successfully! ==="
