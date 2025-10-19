# Usage:
#
#   Fill both items and lemmas (default):
#     bin/rails data:fill_iast
#     bin/rails "data:fill_iast[both]"
#
#   Fill only items:
#     bin/rails "data:fill_iast[items]"
#
#   Fill only lemmas:
#     bin/rails "data:fill_iast[lemmas]"
#
#   Note: In zsh, you must quote the task name when passing arguments,
#         or escape the brackets: data:fill_iast\[both\]
#
# Prerequisites:
#   Ensure the Python transliteration API service is running:
#     lib/transliteration_api/start.sh
#
#   The service should be available on port 5001 (or the port specified
#   in TRANSLITERATION_API_URL environment variable).

namespace :data do
  desc "Fill IAST fields for items and/or lemmas using transliteration service"
  task :fill_iast, [ :models ] => :environment do |_t, args|
    # Default to filling both items and lemmas
    models_to_process = (args[:models] || "both").downcase

    unless [ "items", "lemmas", "both" ].include?(models_to_process)
      puts "Invalid argument. Use: items, lemmas, or both (default: both)"
      exit 1
    end

    service = TransliterationService.new

    # Check if transliteration service is available
    unless service.healthy?
      puts "Error: Transliteration service is not available."
      puts "Please ensure the service is running on #{ENV.fetch('TRANSLITERATION_API_URL', 'http://127.0.0.1:5001')}"
      exit 1
    end

    puts "Transliteration service is healthy. Starting IAST field population..."
    puts ""

    # Process Items
    if [ "items", "both" ].include?(models_to_process)
      puts "Processing Items..."
      items_to_process = Item.where("iast IS NULL OR iast = ''")
      total_items = items_to_process.count

      if total_items.zero?
        puts "  No items need IAST field population."
      else
        puts "  Found #{total_items} items to process"
        processed = 0
        errors = 0

        items_to_process.find_each do |item|
          begin
            # Transliterate from Devanagari to IAST
            iast_text = service.transliterate(item.lemma, from: "Devanagari", to: "IAST")
            item.update_column(:iast, iast_text)
            processed += 1

            if (processed % 100).zero?
              puts "    Processed #{processed}/#{total_items} items..."
            end
          rescue TransliterationService::TransliterationError => e
            errors += 1
            puts "    Error processing item ##{item.id}: #{e.message}"
          end
        end

        puts "  Completed: #{processed} items processed, #{errors} errors"
      end
      puts ""
    end

    # Process Lemmas
    if [ "lemmas", "both" ].include?(models_to_process)
      puts "Processing Lemmas..."
      lemmas_to_process = Lemma.where("iast IS NULL OR iast = ''")
      total_lemmas = lemmas_to_process.count

      if total_lemmas.zero?
        puts "  No lemmas need IAST field population."
      else
        puts "  Found #{total_lemmas} lemmas to process"
        processed = 0
        errors = 0

        lemmas_to_process.find_each do |lemma|
          begin
            # Transliterate from Devanagari to IAST
            iast_text = service.transliterate(lemma.lemma, from: "Devanagari", to: "IAST")
            lemma.update_column(:iast, iast_text)
            processed += 1

            if (processed % 100).zero?
              puts "    Processed #{processed}/#{total_lemmas} lemmas..."
            end
          rescue TransliterationService::TransliterationError => e
            errors += 1
            puts "    Error processing lemma ##{lemma.id}: #{e.message}"
          end
        end

        puts "  Completed: #{processed} lemmas processed, #{errors} errors"
      end
      puts ""
    end

    puts "IAST field population complete!"
  end
end
