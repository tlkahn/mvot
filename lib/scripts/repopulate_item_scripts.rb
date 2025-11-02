#!/usr/bin/env ruby
# frozen_string_literal: true

# Script to repopulate script fields (iast, sharada, etc.) for all items
# This is needed after fixing the bug where item.lemma was being transliterated
# instead of item.form
#
# Usage:
#   rails runner lib/scripts/repopulate_item_scripts.rb
#
# Or to process specific lines:
#   rails runner "line_ids = [1, 2, 3]; load 'lib/scripts/repopulate_item_scripts.rb'"

puts "=== Repopulating Item Script Fields ==="
puts "This will clear and repopulate iast, sharada, etc. for all items"
puts

# Get lines to process
if defined?(line_ids) && line_ids.present?
  lines = Line.where(id: line_ids).includes(originals: :items)
  puts "Processing #{lines.count} specific lines"
else
  # Only process lines that have items
  lines = Line.joins(:originals).distinct.includes(originals: :items)
  puts "Processing all #{lines.count} lines with decomposition data"
end

# Check if transliteration service is available
service = TransliterationService.new
unless service.healthy?
  puts "ERROR: Transliteration service is not available!"
  puts "Please start the service with: lib/transliteration_api/start.sh"
  exit 1
end

puts "Transliteration service is healthy"
puts "Script fields to populate: #{Line::ITEM_SCRIPT_FIELDS.keys.join(', ')}"
puts

# Process items
total_items = 0
updated_items = 0
failed_items = 0

lines.find_each.with_index do |line, index|
  print "\rProcessing line #{index + 1}/#{lines.count}..."

  line.originals.each do |original|
    original.items.each do |item|
      total_items += 1

      # Clear existing script field values to force repopulation
      Line::ITEM_SCRIPT_FIELDS.keys.each do |field_name|
        item.update_column(field_name, nil)
      end

      # Repopulate using the fixed method
      begin
        Line::ITEM_SCRIPT_FIELDS.each do |field_name, target_script|
          transliterated = service.transliterate(item.form, from: "Devanagari", to: target_script)
          item.update_column(field_name, transliterated)
        end
        updated_items += 1
      rescue StandardError => e
        Rails.logger.error "Failed to transliterate item #{item.id} (form: #{item.form}): #{e.message}"
        failed_items += 1
      end
    end
  end
end

puts "\n"
puts "=== Repopulation Complete ==="
puts "Total items processed: #{total_items}"
puts "Successfully updated: #{updated_items}"
puts "Failed: #{failed_items}"
puts
