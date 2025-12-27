# Usage:
#
#   Fill all models (default):
#     bin/rails data:fill_sharada
#     bin/rails "data:fill_sharada[all]"
#
#   Fill only lines:
#     bin/rails "data:fill_sharada[lines]"
#
#   Fill only items:
#     bin/rails "data:fill_sharada[items]"
#
#   Fill only lemmas:
#     bin/rails "data:fill_sharada[lemmas]"
#
#   Fill only fragments:
#     bin/rails "data:fill_sharada[fragments]"
#
#   Exclude fragments (include_fragments=false):
#     bin/rails "data:fill_sharada[all,false]"
#
#   Note: In zsh, you must quote the task name when passing arguments,
#         or escape the brackets: data:fill_sharada\[all\]
#
# Prerequisites:
#   Ensure the Python transliteration API service is running:
#     lib/transliteration_api/start.sh
#
#   The service should be available on port 5001 (or the port specified
#   in TRANSLITERATION_API_URL environment variable).

namespace :data do
  desc "Fill Sharada fields for lines, items, lemmas, and/or fragments using transliteration service"
  task :fill_sharada, [ :models, :include_fragments ] => :environment do |_t, args|
    # Default to filling all models
    models_to_process = (args[:models] || "all").downcase
    # Include fragments by default (pass "false" to exclude)
    include_fragments = args[:include_fragments] != "false"

    unless [ "lines", "items", "lemmas", "fragments", "all" ].include?(models_to_process)
      puts "Invalid argument. Use: lines, items, lemmas, fragments, or all (default: all)"
      exit 1
    end

    service = TransliterationService.new

    # Check if transliteration service is available
    unless service.healthy?
      puts "Error: Transliteration service is not available."
      puts "Please ensure the service is running on #{ENV.fetch('TRANSLITERATION_API_URL', 'http://127.0.0.1:5001')}"
      exit 1
    end

    puts "Transliteration service is healthy. Starting Sharada field population..."
    puts ""

    # Process Lines
    if [ "lines", "all" ].include?(models_to_process)
      puts "Processing Lines..."
      lines_to_process = Line.where("sharada IS NULL OR sharada = ''")
      total_lines = lines_to_process.count

      if total_lines.zero?
        puts "  No lines need Sharada field population."
      else
        puts "  Found #{total_lines} lines to process"
        processed = 0
        errors = 0

        lines_to_process.find_each do |line|
          begin
            # Transliterate from Devanagari to Sharada
            sharada_text = service.transliterate(line.raw_line, from: "Devanagari", to: "Sharada")
            line.update_column(:sharada, sharada_text)
            processed += 1

            if (processed % 100).zero?
              puts "    Processed #{processed}/#{total_lines} lines..."
            end
          rescue TransliterationService::TransliterationError => e
            errors += 1
            puts "    Error processing line ##{line.id}: #{e.message}"
          end
        end

        puts "  Completed: #{processed} lines processed, #{errors} errors"
      end
      puts ""
    end

    # Process Items
    if [ "items", "all" ].include?(models_to_process)
      puts "Processing Items..."
      items_to_process = Item.where("sharada IS NULL OR sharada = ''")
      total_items = items_to_process.count

      if total_items.zero?
        puts "  No items need Sharada field population."
      else
        puts "  Found #{total_items} items to process"
        processed = 0
        errors = 0

        items_to_process.find_each do |item|
          begin
            # Transliterate from Devanagari to Sharada
            sharada_text = service.transliterate(item.form, from: "Devanagari", to: "Sharada")
            item.update_column(:sharada, sharada_text)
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
    if [ "lemmas", "all" ].include?(models_to_process)
      puts "Processing Lemmas..."
      lemmas_to_process = Lemma.where("sharada IS NULL OR sharada = ''")
      total_lemmas = lemmas_to_process.count

      if total_lemmas.zero?
        puts "  No lemmas need Sharada field population."
      else
        puts "  Found #{total_lemmas} lemmas to process"
        processed = 0
        errors = 0

        lemmas_to_process.find_each do |lemma|
          begin
            # Transliterate from Devanagari to Sharada
            sharada_text = service.transliterate(lemma.lemma, from: "Devanagari", to: "Sharada")
            lemma.update_column(:sharada, sharada_text)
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

    # Process SanskritFragments
    if ([ "fragments", "all" ].include?(models_to_process)) && include_fragments
      puts "Processing SanskritFragments..."
      fragments_to_process = SanskritFragment.where("sharada IS NULL OR sharada = ''")
                                             .where("devanagari IS NOT NULL AND devanagari != ''")
      total_fragments = fragments_to_process.count

      if total_fragments.zero?
        puts "  No fragments need Sharada field population."
      else
        puts "  Found #{total_fragments} fragments to process"
        processed = 0
        errors = 0

        fragments_to_process.find_each do |fragment|
          begin
            # Transliterate from Devanagari to Sharada
            sharada_text = service.transliterate(fragment.devanagari, from: "Devanagari", to: "Sharada")
            fragment.update_column(:sharada, sharada_text)
            processed += 1

            if (processed % 100).zero?
              puts "    Processed #{processed}/#{total_fragments} fragments..."
            end
          rescue TransliterationService::TransliterationError => e
            errors += 1
            puts "    Error processing fragment ##{fragment.id}: #{e.message}"
          end
        end

        puts "  Completed: #{processed} fragments processed, #{errors} errors"
      end
      puts ""
    end

    puts "Sharada field population complete!"
  end
end
