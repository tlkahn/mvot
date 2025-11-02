# frozen_string_literal: true

# Rake task to repopulate script fields (iast, sharada, etc.) for all items
# This is needed after fixing the bug where item.lemma was being transliterated
# instead of item.form
#
# Usage:
#
#   Repopulate all items:
#     bin/rails data:repopulate_item_scripts
#     RAILS_ENV=production bin/rails data:repopulate_item_scripts
#
#   Repopulate specific lines by ID:
#     bin/rails "data:repopulate_item_scripts[1,2,3]"
#
#   Note: In zsh, you must quote the task name when passing arguments,
#         or escape the brackets: data:repopulate_item_scripts\[1,2,3\]
#
# Prerequisites:
#   Ensure the Python transliteration API service is running:
#     lib/transliteration_api/start.sh
#
#   The service should be available on port 5001 (or the port specified
#   in TRANSLITERATION_API_URL environment variable).

namespace :data do
  desc "Repopulate script fields (iast, sharada) for items using form instead of lemma"
  task :repopulate_item_scripts, [ :line_ids ] => :environment do |_t, args|
    puts "=== Repopulating Item Script Fields ==="
    puts "This will clear and repopulate iast, sharada, etc. for all items"
    puts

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

    # Get lines to process
    if args[:line_ids].present?
      line_ids = args[:line_ids].split(",").map(&:to_i)
      lines = Line.where(id: line_ids).includes(originals: :items)
      puts "Processing #{lines.count} specific lines (IDs: #{line_ids.join(', ')})"
    else
      # Only process lines that have items
      lines = Line.joins(:originals).distinct.includes(originals: :items)
      puts "Processing all #{lines.count} lines with decomposition data"
    end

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

          # Repopulate using the fixed method (transliterating form, not lemma)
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
  end
end
