# Process Lines Rake Tasks
#
# Available tasks:
#
# 1. Process lines by ID range:
#    bin/rails lines:process[start_id,end_id,mode]
#
#    Examples:
#    bin/rails lines:process[1,10,decompose]
#    bin/rails lines:process[1,10,translate]
#    bin/rails lines:process[100,,decompose]  # From ID 100 onwards
#    bin/rails lines:process[,,translate]     # All lines
#
# 2. Process all lines for a specific work:
#    bin/rails lines:process_work[work_id,mode]
#
#    Examples:
#    bin/rails lines:process_work[11,decompose]
#    bin/rails lines:process_work[11,translate]
#
# 3. Shortcut tasks:
#    bin/rails lines:decompose[start_id,end_id]
#    bin/rails lines:translate[start_id,end_id]
#
# Note: In zsh (macOS default shell), you may need to quote the task name:
#       bin/rails "lines:process[1,10,translate]"

namespace :lines do
  desc "Process lines: decompose or translate (usage: rails lines:process [start_id] [end_id] [mode=decompose|translate])"
  task :process, [ :start_id, :end_id, :mode, :work_id ] => :environment do |t, args|
    mode = args[:mode] || "decompose"

    unless %w[decompose translate].include?(mode)
      puts "Error: Invalid mode '#{mode}'. Use 'decompose' or 'translate'"
      exit 1
    end

    # Build query based on arguments
    query = args[:work_id] ? Line.where(work_id: args[:work_id]) : Line.all

    if args[:start_id] && args[:end_id]
      start_id = args[:start_id].to_i
      end_id = args[:end_id].to_i
      query = query.where(id: start_id..end_id)
      puts "Processing lines #{start_id} to #{end_id} (mode: #{mode})"
    elsif args[:start_id]
      start_id = args[:start_id].to_i
      query = query.where("id >= ?", start_id)
      puts "Processing lines from #{start_id} onwards (mode: #{mode})"
    else
      puts "Processing all lines (mode: #{mode})"
    end

    # Filter based on mode to only process lines that need processing
    if mode == "decompose"
      # Only get lines that have no originals
      query = query.left_joins(:originals)
                   .group("lines.id")
                   .having("COUNT(originals.id) = 0")
    elsif mode == "translate"
      # Only get lines that have no translation
      query = query.where(translation_en: [ nil, "" ])
    end

    # Get IDs first to avoid loading all records into memory
    line_ids = query.order(:id).pluck(:id)

    if line_ids.empty?
      puts "No lines found to process"
      exit 0
    end

    total_count = line_ids.count
    puts "Found #{total_count} lines to process"
    puts "=" * 80
    puts

    success_count = 0
    error_count = 0

    line_ids.each_with_index do |line_id, index|
      # Load one line at a time to minimize memory usage
      line = Line.find(line_id)
      line_number = index + 1
      puts "[#{line_number}/#{total_count}] Processing Line ##{line.id} (#{line.locus || 'no locus'})"
      puts "  Raw: #{line.raw_line[0..80]}#{line.raw_line.length > 80 ? '...' : ''}"

      begin
        if mode == "decompose"
          puts "  ⊳ Analyzing and ingesting..."
          line.analyze_and_ingest!
          success_count += 1
          puts "  ✓ Success: created #{line.originals.count} originals"
        elsif mode == "translate"
          puts "  ⊳ Translating to English..."
          translation = line.translate!(lang: "en")
          success_count += 1
          puts "  ✓ Success: #{translation[0..100]}#{translation.length > 100 ? '...' : ''}"
        end

        # Add a small delay to avoid rate limiting
        sleep 0.5

      rescue StandardError => e
        error_count += 1
        puts "  ✗ Error: #{e.class.name}: #{e.message}"
        puts "    #{e.backtrace.first}" if e.backtrace
      ensure
        # Explicit cleanup to help with memory management
        line = nil
      end

      # Periodic garbage collection for very large datasets
      GC.start if (index + 1) % 100 == 0

      puts
    end

    puts "=" * 80
    puts "Processing completed!"
    puts "Total: #{total_count} lines"
    puts "Success: #{success_count}"
    puts "Errors: #{error_count}"
  end

  desc "Decompose lines (shortcut for process mode=decompose)"
  task :decompose, [ :start_id, :end_id ] => :environment do |t, args|
    Rake::Task["lines:process"].invoke(args[:start_id], args[:end_id], "decompose")
  end

  desc "Translate lines (shortcut for process mode=translate)"
  task :translate, [ :start_id, :end_id ] => :environment do |t, args|
    Rake::Task["lines:process"].invoke(args[:start_id], args[:end_id], "translate")
  end

  desc "Process all lines for a specific work (usage: rails lines:process_work[work_id,mode=decompose|translate])"
  task :process_work, [ :work_id, :mode ] => :environment do |t, args|
    unless args[:work_id]
      puts "Error: work_id is required"
      puts "Usage: bin/rails lines:process_work[work_id,mode]"
      puts "Example: bin/rails lines:process_work[11,translate]"
      exit 1
    end

    work_id = args[:work_id].to_i
    mode = args[:mode] || "decompose"

    unless %w[decompose translate].include?(mode)
      puts "Error: Invalid mode '#{mode}'. Use 'decompose' or 'translate'"
      exit 1
    end

    begin
      work = Work.find(work_id)
      puts "Found work: #{work.name || "Work ##{work_id}"}"
    rescue ActiveRecord::RecordNotFound
      puts "Error: Work with ID #{work_id} not found"
      exit 1
    end

    line_ids = work.lines.pluck(:id)

    if line_ids.empty?
      puts "No lines found for work ##{work_id}"
      exit 0
    end

    start_id = line_ids.min
    end_id = line_ids.max

    puts "Processing #{line_ids.count} lines (IDs: #{start_id}..#{end_id})"
    puts

    Rake::Task["lines:process"].invoke(start_id.to_s, end_id.to_s, mode, work_id)
  end
end
