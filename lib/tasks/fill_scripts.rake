# Usage:
#
#   Fill all scripts for all models (default):
#     bin/rails data:fill_scripts
#     bin/rails "data:fill_scripts[all]"
#
#   Fill only lines:
#     bin/rails "data:fill_scripts[lines]"
#
#   Fill only items:
#     bin/rails "data:fill_scripts[items]"
#
#   Fill only lemmas:
#     bin/rails "data:fill_scripts[lemmas]"
#
#   Fill only fragments:
#     bin/rails "data:fill_scripts[fragments]"
#
#   Exclude fragments (include_fragments=false):
#     bin/rails "data:fill_scripts[all,false]"
#
#   Note: In zsh, you must quote the task name when passing arguments,
#         or escape the brackets: data:fill_scripts\[all\]
#
# Prerequisites:
#   Ensure the Python transliteration API service is running:
#     lib/transliteration_api/start.sh
#
#   The service should be available on port 5001 (or the port specified
#   in TRANSLITERATION_API_URL environment variable).

namespace :data do
  desc "Fill all script fields (IAST, Sharada) for lines, items, lemmas, and/or fragments"
  task :fill_scripts, [ :models, :include_fragments ] => :environment do |_t, args|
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

    puts "Transliteration service is healthy. Starting script field population..."
    puts "Scripts to populate: IAST, Sharada"
    puts ""

    # Process Lines
    if [ "lines", "all" ].include?(models_to_process)
      puts "Processing Lines..."
      lines_to_process = Line.where(
        "(iast IS NULL OR iast = '') OR (sharada IS NULL OR sharada = '')"
      )
      total_lines = lines_to_process.count

      if total_lines.zero?
        puts "  No lines need script field population."
      else
        puts "  Found #{total_lines} lines to process"
        processed = 0
        errors = 0

        lines_to_process.find_each do |line|
          begin
            updated = false

            if line.iast.blank?
              iast_text = service.transliterate(line.raw_line, from: "Devanagari", to: "IAST")
              line.update_column(:iast, iast_text)
              updated = true
            end

            if line.sharada.blank?
              sharada_text = service.transliterate(line.raw_line, from: "Devanagari", to: "Sharada")
              line.update_column(:sharada, sharada_text)
              updated = true
            end

            processed += 1 if updated

            if (processed % 100).zero? && processed > 0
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
      items_to_process = Item.where(
        "(iast IS NULL OR iast = '') OR (sharada IS NULL OR sharada = '')"
      )
      total_items = items_to_process.count

      if total_items.zero?
        puts "  No items need script field population."
      else
        puts "  Found #{total_items} items to process"
        processed = 0
        errors = 0

        items_to_process.find_each do |item|
          begin
            updated = false

            # IAST uses lemma, Sharada uses form (matching existing tasks)
            if item.iast.blank?
              iast_text = service.transliterate(item.lemma, from: "Devanagari", to: "IAST")
              item.update_column(:iast, iast_text)
              updated = true
            end

            if item.sharada.blank?
              sharada_text = service.transliterate(item.form, from: "Devanagari", to: "Sharada")
              item.update_column(:sharada, sharada_text)
              updated = true
            end

            processed += 1 if updated

            if (processed % 100).zero? && processed > 0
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
      lemmas_to_process = Lemma.where(
        "(iast IS NULL OR iast = '') OR (sharada IS NULL OR sharada = '')"
      )
      total_lemmas = lemmas_to_process.count

      if total_lemmas.zero?
        puts "  No lemmas need script field population."
      else
        puts "  Found #{total_lemmas} lemmas to process"
        processed = 0
        errors = 0

        lemmas_to_process.find_each do |lemma|
          begin
            updated = false

            if lemma.iast.blank?
              iast_text = service.transliterate(lemma.lemma, from: "Devanagari", to: "IAST")
              lemma.update_column(:iast, iast_text)
              updated = true
            end

            if lemma.sharada.blank?
              sharada_text = service.transliterate(lemma.lemma, from: "Devanagari", to: "Sharada")
              lemma.update_column(:sharada, sharada_text)
              updated = true
            end

            processed += 1 if updated

            if (processed % 100).zero? && processed > 0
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
      fragments_to_process = SanskritFragment
                             .where("devanagari IS NOT NULL AND devanagari != ''")
                             .where("(iast IS NULL OR iast = '') OR (sharada IS NULL OR sharada = '')")
      total_fragments = fragments_to_process.count

      if total_fragments.zero?
        puts "  No fragments need script field population."
      else
        puts "  Found #{total_fragments} fragments to process"
        processed = 0
        errors = 0

        fragments_to_process.find_each do |fragment|
          begin
            updated = false

            if fragment.iast.blank?
              iast_text = service.transliterate(fragment.devanagari, from: "Devanagari", to: "IAST")
              fragment.update_column(:iast, iast_text)
              updated = true
            end

            if fragment.sharada.blank?
              sharada_text = service.transliterate(fragment.devanagari, from: "Devanagari", to: "Sharada")
              fragment.update_column(:sharada, sharada_text)
              updated = true
            end

            processed += 1 if updated

            if (processed % 100).zero? && processed > 0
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

    puts "All script field population complete!"
  end
end
