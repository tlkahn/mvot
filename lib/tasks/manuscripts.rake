namespace :manuscripts do
  desc "Import the pages and lines of a witness from sharada-htr, such as path/to/sharada-htr/witnesses/A9. APPLY=yes saves them"
  task :import_lines, [ :directory ] => [ :environment, "db:abort_if_pending_migrations" ] do |_t, args|
    require Rails.root.join("lib/scripts/manuscript_lines_import")
    abort "Usage: bin/rails \"manuscripts:import_lines[path/to/sharada-htr/witnesses/A9]\"" if args[:directory].blank?

    exit 1 unless ManuscriptLinesImport.new(args[:directory]).run(apply: ENV["APPLY"] == "yes")
  end

  desc "Repair the links of readings to their scans, and give readings the image of their page if there is one. APPLY=yes saves it"
  task link_images: [ :environment, "db:abort_if_pending_migrations" ] do
    require Rails.root.join("lib/scripts/reading_images")
    exit 1 unless ReadingImages.new.run(apply: ENV["APPLY"] == "yes")
  end

  desc "Convert PDF page to deep-zoom tiles and update related readings"
  task :generate_tiles, [ :pdf_path, :page_num, :output_name ] => :environment do |_t, args|
    pdf_path = args[:pdf_path]
    page_num = args[:page_num] || "1"
    output_name = args[:output_name]

    abort "Usage: rake manuscripts:generate_tiles[pdf_path,page_num,output_name]" unless pdf_path && output_name

    dzi_output = Rails.root.join("public/manuscripts", output_name)
    if File.exist?("#{dzi_output}.dzi")
      puts "Using the image that is there. To make it again, delete it first."
    else
      # Check dependencies
      abort "pdftoppm not found. Install with: brew install poppler" unless system("which pdftoppm > /dev/null 2>&1")
      abort "vips not found. Install with: brew install vips" unless system("which vips > /dev/null 2>&1")

      FileUtils.mkdir_p(dzi_output.dirname)
      temp_png_base = Rails.root.join("tmp", "manuscript_#{dzi_output.basename}")

      puts "Extracting page #{page_num} from PDF..."
      system("pdftoppm", "-png", "-f", page_num, "-l", page_num, "-r", "150", pdf_path, temp_png_base.to_s)

      # pdftoppm adds page number suffix (e.g., -1.png)
      actual_png = Dir.glob("#{temp_png_base}*.png").first
      abort "Failed to extract PDF page" unless actual_png && File.exist?(actual_png)

      puts "Generating DZI tiles..."
      system("vips", "dzsave", actual_png, dzi_output.to_s, "--tile-size", "256")
      FileUtils.rm_f(actual_png)
    end

    # Get page dimensions for coordinate transformation (per-page, not overall PDF)
    # Use -f/-l flags to get specific page dimensions (PDFs can have variable page sizes)
    page_info = `pdfinfo -box -f #{page_num} -l #{page_num} "#{pdf_path}" 2>/dev/null`
    pdf_width = pdf_height = nil
    # Try MediaBox first (what pdftoppm renders), then Page size
    if page_info =~ /MediaBox:\s+[\d.]+\s+[\d.]+\s+([\d.]+)\s+([\d.]+)/
      pdf_width, pdf_height = $1.to_f.to_i, $2.to_f.to_i
    elsif page_info =~ /Page\s+\d+\s+size:\s+([\d.]+)\s+x\s+([\d.]+)/
      pdf_width, pdf_height = $1.to_f.to_i, $2.to_f.to_i
    elsif page_info =~ /Page size:\s+([\d.]+)\s+x\s+([\d.]+)/
      pdf_width, pdf_height = $1.to_f.to_i, $2.to_f.to_i
    end

    # The marker of a reading cannot be placed without it
    abort "Cannot read the size of page #{page_num} in #{pdf_path}. No reading was changed. Is the file there, and poppler installed?" unless pdf_height

    # Get image dimensions from generated DZI
    dzi_file = "#{dzi_output}.dzi"
    image_width = image_height = nil
    if File.exist?(dzi_file)
      dzi_content = File.read(dzi_file)
      image_width = $1.to_i if dzi_content =~ /Width="(\d+)"/
      image_height = $1.to_i if dzi_content =~ /Height="(\d+)"/
    end

    puts "\nDone! The image:"
    puts "  - public/manuscripts/#{output_name}.dzi"
    puts "  - public/manuscripts/#{output_name}_files/"

    # Auto-update readings that reference this PDF and page
    page_index = page_num.to_i - 1  # Readings use 0-based page index
    dzi_path = "#{output_name}.dzi"
    updated_count = 0

    Reading.find_each do |reading|
      next if reading.pdf_link.blank?

      pdf_link = reading.pdf_link.is_a?(String) ? JSON.parse(reading.pdf_link) : reading.pdf_link
      next unless pdf_link.is_a?(Hash)

      # Check if this reading references the same PDF and page
      url = pdf_link["url"].to_s
      reading_page = pdf_link["page"]

      next unless url.include?(pdf_path) && reading_page == page_index

      # Update the reading's pdf_link with tile info
      pdf_link["dzi_path"] = dzi_path
      pdf_link["page_height"] = pdf_height if pdf_height
      pdf_link["page_width"] = pdf_width if pdf_width
      pdf_link["image_width"] = image_width if image_width
      pdf_link["image_height"] = image_height if image_height

      reading.update!(pdf_link: pdf_link)
      updated_count += 1
    end

    if updated_count > 0
      puts "\n✓ Updated #{updated_count} reading(s) with dzi_path and dimensions"
    else
      puts "\nNo readings found for this PDF page. Manual update may be needed."
      puts "Add to pdf_link JSON:"
      puts "  \"page_height\": #{pdf_height},"
      puts "  \"page_width\": #{pdf_width},"
      puts "  \"image_width\": #{image_width},"
      puts "  \"image_height\": #{image_height},"
      puts "  \"dzi_path\": \"#{dzi_path}\""
    end
  end

  desc "Get PDF page dimensions"
  task :page_info, [ :pdf_path ] do |_t, args|
    abort "Usage: rake manuscripts:page_info[pdf_path]" unless args[:pdf_path]
    abort "pdfinfo not found. Install with: brew install poppler" unless system("which pdfinfo > /dev/null 2>&1")

    system("pdfinfo", args[:pdf_path])
  end

  desc "Generate tiles for all readings that don't have dzi_path yet"
  task :generate_all_tiles, [ :output_dir ] => :environment do |_t, args|
    require Rails.root.join("lib/scripts/reading_images")
    output_dir = args[:output_dir] || "manuscripts"

    # Check dependencies first
    abort "pdftoppm not found. Install with: brew install poppler" unless system("which pdftoppm > /dev/null 2>&1")
    abort "vips not found. Install with: brew install vips" unless system("which vips > /dev/null 2>&1")

    # Collect unique PDF+page combinations
    pdf_pages = {}

    Reading.where.not(pdf_link: nil).where.not(pdf_link: {}).find_each do |r|
      pdf_link = r.pdf_link.is_a?(String) && r.pdf_link.present? ? JSON.parse(r.pdf_link) : r.pdf_link
      next unless pdf_link.is_a?(Hash)
      next if pdf_link["dzi_path"].present?  # Skip already processed

      url = pdf_link["url"].to_s
      page = pdf_link["page"]

      if url =~ /skim:\/\/(.+\.pdf)/
        pdf_path = $1.split("#").first
        key = "#{pdf_path}|#{page}"
        pdf_pages[key] ||= { path: pdf_path, page: page, count: 0 }
        pdf_pages[key][:count] += 1
      end
    end

    if pdf_pages.empty?
      puts "All readings already have dzi_path. Nothing to do."
      exit
    end

    puts "Found #{pdf_pages.size} unique PDF+page combinations to process"
    puts "Output directory: #{output_dir}/\n\n"

    pdf_pages.each_with_index do |(key, info), index|
      pdf_path = info[:path]
      page_num = info[:page] + 1  # Convert to 1-based

      output_name = ReadingImages.image_name(output_dir, pdf_path, page_num)

      puts "=" * 60
      puts "[#{index + 1}/#{pdf_pages.size}] Processing: #{File.basename(pdf_path)} page #{page_num}"
      puts "  (#{info[:count]} readings will be updated)"
      puts "=" * 60

      # Check if PDF exists
      unless File.exist?(pdf_path)
        puts "⚠ Skipping: PDF not found at #{pdf_path}\n\n"
        next
      end

      # Invoke the generate_tiles task
      Rake::Task["manuscripts:generate_tiles"].reenable
      Rake::Task["manuscripts:generate_tiles"].invoke(pdf_path, page_num.to_s, output_name)

      puts "\n"
    end

    puts "=" * 60
    puts "All done!"
    puts "=" * 60
  end
end
