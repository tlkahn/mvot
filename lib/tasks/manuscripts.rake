namespace :manuscripts do
  desc "Convert PDF page to deep-zoom tiles and update related readings"
  task :generate_tiles, [ :pdf_path, :page_num, :output_name ] => :environment do |_t, args|
    pdf_path = args[:pdf_path]
    page_num = args[:page_num] || "1"
    output_name = args[:output_name]

    abort "Usage: rake manuscripts:generate_tiles[pdf_path,page_num,output_name]" unless pdf_path && output_name

    # Check dependencies
    abort "pdftoppm not found. Install with: brew install poppler" unless system("which pdftoppm > /dev/null 2>&1")
    abort "vips not found. Install with: brew install vips" unless system("which vips > /dev/null 2>&1")

    output_dir = Rails.root.join("public/manuscripts", File.dirname(output_name))
    FileUtils.mkdir_p(output_dir)

    base_name = File.basename(output_name)
    temp_png_base = Rails.root.join("tmp", "manuscript_#{base_name}")

    puts "Extracting page #{page_num} from PDF..."
    system("pdftoppm", "-png", "-f", page_num, "-l", page_num, "-r", "150", pdf_path, temp_png_base.to_s)

    # pdftoppm adds page number suffix (e.g., -1.png)
    actual_png = Dir.glob("#{temp_png_base}*.png").first
    abort "Failed to extract PDF page" unless actual_png && File.exist?(actual_png)

    puts "Generating DZI tiles..."
    dzi_output = Rails.root.join("public/manuscripts", output_name)
    system("vips", "dzsave", actual_png, dzi_output.to_s, "--tile-size", "256")

    # Get page dimensions for coordinate transformation
    page_info = `pdfinfo "#{pdf_path}" 2>/dev/null`
    pdf_width = pdf_height = nil
    if page_info =~ /Page size:\s+([\d.]+)\s+x\s+([\d.]+)/
      pdf_width, pdf_height = $1.to_f.to_i, $2.to_f.to_i
    end

    # Get image dimensions from generated DZI
    dzi_file = "#{dzi_output}.dzi"
    image_width = image_height = nil
    if File.exist?(dzi_file)
      dzi_content = File.read(dzi_file)
      image_width = $1.to_i if dzi_content =~ /Width="(\d+)"/
      image_height = $1.to_i if dzi_content =~ /Height="(\d+)"/
    end

    # Cleanup
    FileUtils.rm_f(actual_png)

    puts "\nDone! Files created:"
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
end
