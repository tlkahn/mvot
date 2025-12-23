# Usage:
#
#   Generate LaTeX for VBh Critical Edition:
#     bin/rails "book:compile[vbh_critical_edition,latex]"
#
#   Generate PDF for VBh Critical Edition:
#     bin/rails "book:compile[vbh_critical_edition,pdf]"
#
#   List available book configurations:
#     bin/rails book:list
#
#   Validate a book configuration:
#     bin/rails "book:validate[vbh_critical_edition]"
#
#   Note: In zsh, you must quote the task name when passing arguments,
#         or escape the brackets: book:compile\[vbh_critical_edition,latex\]
#
# Book structure configurations are stored in:
#   config/book_structures/*.yml
#

namespace :book do
  desc "List available book configurations"
  task list: :environment do
    config_dir = Rails.root.join("config", "book_structures")

    unless config_dir.exist?
      puts "No book configurations found."
      puts "Create YAML files in: #{config_dir}"
      exit 1
    end

    configs = Dir.glob(config_dir.join("*.yml")).reject { |f| File.basename(f).start_with?("_") }

    if configs.empty?
      puts "No book configurations found in #{config_dir}"
      exit 1
    end

    puts "Available book configurations:"
    puts ""

    configs.each do |config_path|
      name = File.basename(config_path, ".yml")
      begin
        config = YAML.safe_load(File.read(config_path))
        title = config["title"] || "Untitled"
        work_id = config["work_id"]
        work = Work.find_by(id: work_id)
        work_name = work&.name || "(Work ID: #{work_id} not found)"

        puts "  #{name}"
        puts "    Title: #{title}"
        puts "    Work: #{work_name}"
        puts ""
      rescue => e
        puts "  #{name}"
        puts "    Error loading config: #{e.message}"
        puts ""
      end
    end
  end

  desc "Validate a book configuration"
  task :validate, [ :config_name ] => :environment do |_t, args|
    config_name = args[:config_name]

    if config_name.blank?
      puts "Usage: bin/rails \"book:validate[config_name]\""
      puts "Run 'bin/rails book:list' to see available configurations."
      exit 1
    end

    config_path = Rails.root.join("config", "book_structures", "#{config_name}.yml")

    unless File.exist?(config_path)
      puts "Configuration not found: #{config_path}"
      puts "Run 'bin/rails book:list' to see available configurations."
      exit 1
    end

    puts "Validating book configuration: #{config_name}"
    puts ""

    begin
      compiler = BookCompiler.new(config_path)

      puts "Configuration loaded successfully"
      puts "  Title: #{compiler.config['title']}"
      puts "  Work: #{compiler.work.name} (ID: #{compiler.work.id})"
      puts "  Chapters: #{compiler.chapter_sections.count}"
      puts ""

      if compiler.valid?
        puts "Validation passed!"
        puts ""
        puts "Structure:"
        compiler.structure.each_with_index do |section, i|
          case section["type"]
          when "frontmatter"
            puts "  #{i + 1}. Frontmatter: #{section['content']}"
          when "chapter"
            puts "  #{i + 1}. Chapter: #{section['file']} (#{section['title'] || 'title from markdown'})"
          when "main"
            puts "  #{i + 1}. Main: #{section['title']}"
          when "backmatter"
            puts "  #{i + 1}. Backmatter: #{section['content']}"
          end
        end
      else
        puts "Validation failed:"
        compiler.errors.each do |error|
          puts "  - #{error}"
        end
        exit 1
      end
    rescue BookCompiler::ConfigurationError => e
      puts "Configuration error: #{e.message}"
      exit 1
    end
  end

  desc "Compile a book to LaTeX or PDF"
  task :compile, [ :config_name, :format ] => :environment do |_t, args|
    config_name = args[:config_name]
    format = (args[:format] || "latex").downcase

    if config_name.blank?
      puts "Usage: bin/rails \"book:compile[config_name,format]\""
      puts ""
      puts "Arguments:"
      puts "  config_name - Name of the book configuration (without .yml extension)"
      puts "  format      - Output format: 'latex' or 'pdf' (default: latex)"
      puts ""
      puts "Examples:"
      puts "  bin/rails \"book:compile[vbh_critical_edition,latex]\""
      puts "  bin/rails \"book:compile[vbh_critical_edition,pdf]\""
      puts ""
      puts "Run 'bin/rails book:list' to see available configurations."
      exit 1
    end

    unless %w[latex pdf].include?(format)
      puts "Invalid format: #{format}"
      puts "Valid formats: latex, pdf"
      exit 1
    end

    config_path = Rails.root.join("config", "book_structures", "#{config_name}.yml")

    unless File.exist?(config_path)
      puts "Configuration not found: #{config_path}"
      puts "Run 'bin/rails book:list' to see available configurations."
      exit 1
    end

    puts "Compiling book: #{config_name}"
    puts "Format: #{format}"
    puts ""

    begin
      compiler = BookCompiler.new(config_path)

      puts "Configuration loaded:"
      puts "  Title: #{compiler.config['title']}"
      puts "  Work: #{compiler.work.name} (ID: #{compiler.work.id})"
      puts "  Lines: #{compiler.work.lines.count}"
      puts ""

      unless compiler.valid?
        puts "Validation failed:"
        compiler.errors.each do |error|
          puts "  - #{error}"
        end
        exit 1
      end

      output_dir = Rails.root.join("tmp", "book_exports")
      FileUtils.mkdir_p(output_dir)

      if format == "latex"
        puts "Generating LaTeX..."

        latex = compiler.generate_latex
        timestamp = Time.current.strftime("%Y%m%d_%H%M%S")
        filename = "#{config_name}_#{timestamp}.tex"
        output_path = output_dir.join(filename)

        File.write(output_path, latex)

        puts ""
        puts "LaTeX generated successfully!"
        puts "Output: #{output_path}"
        puts "Size: #{File.size(output_path)} bytes"
      else
        puts "Generating PDF (this may take a while)..."
        puts ""

        pdf_path = compiler.compile_pdf(output_dir: output_dir)

        puts ""
        puts "PDF generated successfully!"
        puts "Output: #{pdf_path}"
        puts "Size: #{File.size(pdf_path)} bytes"
      end
    rescue BookCompiler::ConfigurationError => e
      puts "Configuration error: #{e.message}"
      exit 1
    rescue BookCompiler::ChapterNotFoundError => e
      puts "Chapter not found: #{e.message}"
      exit 1
    rescue BookCompiler::CompilationError => e
      puts "Compilation error: #{e.message}"
      exit 1
    rescue => e
      puts "Unexpected error: #{e.message}"
      puts e.backtrace.first(10).join("\n")
      exit 1
    end
  end

  desc "Quick compile LaTeX for a work by ID (uses default options)"
  task :quick, [ :work_id, :format ] => :environment do |_t, args|
    work_id = args[:work_id]&.to_i
    format = (args[:format] || "latex").downcase

    if work_id.blank? || work_id.zero?
      puts "Usage: bin/rails \"book:quick[work_id,format]\""
      puts ""
      puts "Arguments:"
      puts "  work_id - ID of the Work to export"
      puts "  format  - Output format: 'latex' or 'pdf' (default: latex)"
      puts ""
      puts "Example:"
      puts "  bin/rails \"book:quick[6,latex]\"  # Export VBh (work_id: 6)"
      puts ""
      puts "Note: This uses default export options. For customization,"
      puts "      create a book structure YAML file in config/book_structures/"
      exit 1
    end

    work = Work.find_by(id: work_id)
    unless work
      puts "Work not found with ID: #{work_id}"
      exit 1
    end

    unless %w[latex pdf].include?(format)
      puts "Invalid format: #{format}"
      puts "Valid formats: latex, pdf"
      exit 1
    end

    puts "Quick export for work: #{work.name} (ID: #{work.id})"
    puts "Format: #{format}"
    puts "Lines: #{work.lines.count}"
    puts ""

    output_dir = Rails.root.join("tmp", "book_exports")
    FileUtils.mkdir_p(output_dir)

    timestamp = Time.current.strftime("%Y%m%d_%H%M%S")
    base_name = work.slug.presence || "work_#{work.id}"

    if format == "latex"
      puts "Generating LaTeX..."

      exporter = LatexExporter.new(work)
      latex = exporter.export

      filename = "#{base_name}_#{timestamp}.tex"
      output_path = output_dir.join(filename)
      File.write(output_path, latex)

      puts ""
      puts "LaTeX generated successfully!"
      puts "Output: #{output_path}"
      puts "Size: #{File.size(output_path)} bytes"
    else
      puts "Generating PDF (this may take a while)..."

      exporter = LatexExporter.new(work)
      latex = exporter.export

      tex_filename = "#{base_name}_#{timestamp}.tex"
      pdf_filename = "#{base_name}_#{timestamp}.pdf"
      tex_path = output_dir.join(tex_filename)
      pdf_path = output_dir.join(pdf_filename)

      File.write(tex_path, latex)

      # Compile to PDF
      Dir.chdir(output_dir) do
        2.times { system("xelatex", "-interaction=nonstopmode", tex_filename, out: File::NULL, err: File::NULL) }
        system("biber", base_name + "_" + timestamp, out: File::NULL, err: File::NULL)
        2.times { system("xelatex", "-interaction=nonstopmode", tex_filename, out: File::NULL, err: File::NULL) }

        # Cleanup auxiliary files
        %w[.aux .log .out .toc .bbl .bcf .blg .run.xml .synctex.gz].each do |ext|
          FileUtils.rm_f("#{base_name}_#{timestamp}#{ext}")
        end
      end

      if File.exist?(pdf_path)
        puts ""
        puts "PDF generated successfully!"
        puts "Output: #{pdf_path}"
        puts "Size: #{File.size(pdf_path)} bytes"
      else
        puts ""
        puts "PDF compilation failed. Check that xelatex is installed."
        puts "LaTeX source available at: #{tex_path}"
      end
    end
  end
end
