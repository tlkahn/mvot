# Service to compile book-length documents from YAML configuration
# Combines markdown chapters with LatexExporter output into a complete LaTeX/PDF book
class BookCompiler
  class ConfigurationError < StandardError; end
  class ChapterNotFoundError < StandardError; end
  class CompilationError < StandardError; end

  attr_reader :config, :work, :errors, :logs

  # Initialize with path to YAML configuration file
  # @param config_path [String, Pathname] Path to the YAML configuration file
  def initialize(config_path)
    @config_path = Pathname.new(config_path)
    @errors = []
    @logs = []
    @markdown_converter = MarkdownToLatexConverter.new

    load_config!
    load_work!
  end

  # Get the document structure from config
  # @return [Array<Hash>] Array of structure section hashes
  def structure
    @config["structure"] || []
  end

  # Get chapter sections from structure
  # @return [Array<Hash>] Array of chapter section hashes
  def chapter_sections
    structure.select { |s| s["type"] == "chapter" }
  end

  # Get the main collation section
  # @return [Hash, nil] The main section hash or nil
  def main_section
    structure.find { |s| s["type"] == "main" }
  end

  # Validate the configuration and all referenced files
  # @return [Boolean] true if valid, false otherwise
  def valid?
    @errors = []

    validate_chapters_directory
    validate_chapter_files
    validate_main_section

    @errors.empty?
  end

  # Convert a chapter section's markdown file to LaTeX
  # @param chapter_section [Hash] The chapter section from structure
  # @return [String] LaTeX content for the chapter
  def convert_chapter(chapter_section)
    chapter_file = chapter_section["file"]
    chapter_path = chapters_dir.join(chapter_file)

    unless File.exist?(chapter_path)
      raise ChapterNotFoundError, "Chapter file not found: #{chapter_path}"
    end

    markdown_content = File.read(chapter_path)

    # Extract title from YAML config or markdown heading
    title = chapter_section["title"] || extract_title_from_markdown(markdown_content)

    # Create converter with base_path set to the markdown file's directory for image path resolution
    converter = MarkdownToLatexConverter.new(base_path: chapter_path.dirname.to_s)

    # Convert markdown to LaTeX (without document structure)
    latex_body = converter.convert(markdown_content)

    # Remove the heading from body if we extracted it as title
    if title.present?
      # Remove first heading from body to avoid duplication
      latex_body = latex_body.sub(/^\s*\\(sub)*section\*?\{[^}]*\}\s*\n?/, "")
    end

    # Wrap in chapter command
    chapter_latex = []
    chapter_latex << "\\chapter{#{escape_latex(title)}}" if title.present?
    chapter_latex << latex_body

    chapter_latex.join("\n\n")
  end

  # Export the main collation using LatexExporter
  # @return [String] LaTeX content for the main collation (without preamble/postamble)
  def export_main_collation
    main = main_section
    return "" unless main

    export_options = build_export_options(main["export_options"] || {})

    exporter = LatexExporter.new(@work, **export_options)
    exporter.export
  end

  # Generate the complete LaTeX document
  # @return [String] Complete LaTeX document
  def generate_latex
    parts = []

    # Document preamble
    parts << generate_preamble

    # Begin document
    parts << "\\begin{document}"

    # Track if we've started appendix mode
    appendix_started = false

    # Process each structure section
    structure.each do |section|
      case section["type"]
      when "frontmatter"
        parts << generate_frontmatter(section)
      when "chapter"
        parts << convert_chapter(section)
      when "main"
        parts << generate_main_section(section)
      when "appendix"
        # Start appendix mode if not already started (changes numbering to A, B, C...)
        unless appendix_started
          parts << "\\appendix"
          appendix_started = true
        end
        parts << convert_chapter(section)
      when "backmatter"
        parts << generate_backmatter(section)
      end
    end

    # End document
    parts << "\\end{document}"

    parts.compact.join("\n\n")
  end

  # Compile the LaTeX to PDF
  # @param output_dir [String, Pathname] Directory to output the PDF
  # @return [String] Path to the generated PDF
  def compile_pdf(output_dir: nil)
    output_dir ||= Rails.root.join("tmp", "book_exports")
    output_dir = Pathname.new(output_dir)
    FileUtils.mkdir_p(output_dir)

    # Generate unique filename based on config title
    base_name = @config["title"].to_s.parameterize.presence || "book"
    timestamp = Time.current.strftime("%Y%m%d_%H%M%S")
    tex_filename = "#{base_name}_#{timestamp}.tex"
    pdf_filename = "#{base_name}_#{timestamp}.pdf"

    tex_path = output_dir.join(tex_filename)
    pdf_path = output_dir.join(pdf_filename)

    # Write LaTeX to file
    latex = generate_latex
    File.write(tex_path, latex)

    # Run xelatex compilation (4 passes for bibliography)
    compile_latex_to_pdf(tex_path, output_dir)

    unless File.exist?(pdf_path)
      raise CompilationError, "PDF compilation failed - output file not created"
    end

    pdf_path.to_s
  end

  private

  def load_config!
    unless @config_path.exist?
      raise ConfigurationError, "Configuration file not found: #{@config_path}"
    end

    begin
      @config = YAML.safe_load(File.read(@config_path), permitted_classes: [ Symbol ])
    rescue Psych::SyntaxError => e
      raise ConfigurationError, "Invalid YAML syntax: #{e.message}"
    end

    validate_required_fields!
  end

  def validate_required_fields!
    required_fields = %w[title work_id structure]

    missing = required_fields.select { |field| @config[field].blank? }
    if missing.any?
      raise ConfigurationError, "Missing required fields: #{missing.join(', ')}"
    end
  end

  def load_work!
    @work = Work.find_by(id: @config["work_id"])
    unless @work
      raise ConfigurationError, "Work not found with ID: #{@config['work_id']}"
    end
  end

  def chapters_dir
    dir = @config["chapters_dir"]
    return Pathname.new(dir) if dir.present?

    # Default to config file's directory
    @config_path.dirname
  end

  def validate_chapters_directory
    unless chapters_dir.directory?
      @errors << "Chapters directory does not exist: #{chapters_dir}"
    end
  end

  def validate_chapter_files
    chapter_sections.each do |chapter|
      file_path = chapters_dir.join(chapter["file"])
      unless File.exist?(file_path)
        @errors << "Chapter file not found: #{chapter['file']}"
      end
    end
  end

  def validate_main_section
    unless main_section
      @errors << "No main section defined in structure"
    end
  end

  def extract_title_from_markdown(markdown)
    # Match first heading (# or ##)
    if markdown =~ /^\s*##?\s+(.+)$/
      $1.strip
    end
  end

  def build_export_options(config_options)
    # Default options for book compilation (no preamble/postamble)
    defaults = {
      include_preamble: false,
      include_postamble: false,
      include_bibliography: false  # Book handles bibliography separately
    }

    # Keys that should have symbol values
    symbol_value_keys = %i[script numbering_style apparatus_position apparatus_style bibliography_style]

    # Symbolize keys and convert appropriate values to symbols
    symbolized = config_options.transform_keys(&:to_sym).transform_values.with_index do |value, _|
      value
    end

    # Convert string values to symbols for known symbol-valued options
    symbolized.each do |key, value|
      if symbol_value_keys.include?(key) && value.is_a?(String)
        symbolized[key] = value.to_sym
      end
    end

    defaults.merge(symbolized)
  end

  def generate_preamble
    doc_options = @config["document_options"] || {}
    metadata = @config["metadata"] || {}

    # Build document class options
    class_options = []
    class_options << doc_options["paper"] if doc_options["paper"]
    class_options << doc_options["fontsize"] if doc_options["fontsize"]
    class_options << "twoside" if doc_options["twoside"]
    options_str = class_options.any? ? "[#{class_options.join(',')}]" : ""

    document_class = doc_options["documentclass"] || "book"

    # Collect all manuscripts for commands
    manuscripts = collect_all_manuscripts

    # Build biblatex config
    biblatex_config = build_biblatex_config(doc_options["bibliography_style"])

    <<~LATEX.strip
      \\documentclass#{options_str}{#{document_class}}
      \\usepackage[nofamiliar,series]{reledmac}
      \\usepackage{fontspec}
      \\usepackage{polyglossia}
      \\usepackage{fancyhdr}
      \\usepackage{xspace}
      \\usepackage{hyperref}
      \\usepackage[vskip=0pt,leftmargin=1em,rightmargin=0pt]{quoting}
      \\usepackage{amsmath,amssymb}
      \\usepackage{textcomp}
      \\usepackage{array}
      \\usepackage{longtable}
      \\usepackage{booktabs}
      \\usepackage{graphicx}
      \\usepackage{calc}
      \\usepackage{pdflscape}
      \\usepackage{adjustbox}
      \\usepackage{rotating}
      \\graphicspath{{#{chapters_dir}/}}
#{biblatex_config}
      \\setdefaultlanguage{english}
      \\setotherlanguage{sanskrit}
      \\defaultfontfeatures{Renderer=Harfbuzz}

      \\setromanfont[SmallCapsFont={SFabiol Small Caps}, ItalicFont={SFabiol Italic}, BoldItalicFont={SFabiol SemiBold Italic}]{SFabiol}
      \\setmonofont[Scale=MatchLowercase]{PragmataPro}

      \\newfontfamily\\sharadafont[
        Script=Sharada,
        Scale=MatchUppercase
      ]{Satisar Sharada}

      \\newcommand{\\sharada}[1]{{\\sharadafont #1}}

      \\providecommand{\\tightlist}{%
      \\setlength{\\itemsep}{0pt}\\setlength{\\parskip}{0pt}}

      % Pandoc image handling
      \\makeatletter
      \\newsavebox\\pandoc@box
      \\newcommand*\\pandocbounded[1]{%
        \\sbox\\pandoc@box{#1}%
        \\Gscale@div\\@tempa{\\textheight}{\\dimexpr\\ht\\pandoc@box+\\dp\\pandoc@box\\relax}%
        \\Gscale@div\\@tempb{\\linewidth}{\\wd\\pandoc@box}%
        \\ifdim\\@tempb\\p@<\\@tempa\\p@\\let\\@tempa\\@tempb\\fi
        \\ifdim\\@tempa\\p@<\\p@\\scalebox{\\@tempa}{\\usebox\\pandoc@box}%
        \\else\\usebox{\\pandoc@box}%
        \\fi
      }
      \\makeatother

      % Pandoc longtable handling - define 'none' counter for captionless tables
      \\newcounter{none}

      \\usepackage{adforn}

      % Section divider
      \\newcommand{\\sectiondivider}{%
        \\par\\smallskip
        \\begin{center}
          *\\enspace*\\enspace*
        \\end{center}
        \\smallskip\\par
      }

      % Verse divider
      \\newcommand{\\versedivider}{%
        \\par\\bigskip
        \\begin{center}
          \\rule{0.15\\textwidth}{0.4pt}\\quad\\adforn{36}\\quad\\rule{0.15\\textwidth}{0.4pt}
        \\end{center}
        \\bigskip\\par
      }

      % Footnote/endnote configuration
      \\Xarrangement[B]{paragraph}
      \\Xlemmaseparator[A]{]}
      \\Xlemmaseparator[B]{:}
      \\Xnolemmaseparator[C]
      \\Xnolemmaseparator[D]
      \\Xnolemmaseparator[E]

      % No paragraph indentation in numbered verses (Sanskrit verse style)
      \\setlength{\\parindent}{0pt}

      % Sanskrit font setup
      \\newfontfamily\\devanagarifont{Noto Sans Devanagari}[Script=Devanagari]

      % Fancy header configuration
      \\pagestyle{fancy}
      \\fancyhead{}
      \\fancyhead[CE]{\\addfontfeature{LetterSpace=13.0}%
          \\textsc{#{escape_latex(@config['title'])}}}
      \\fancyhead[CO]{\\addfontfeature{LetterSpace=13.0}\\textsc{#{escape_latex(@config['title'])}}}
      \\renewcommand{\\headrulewidth}{0pt}
      \\renewcommand{\\footrulewidth}{0pt}

      % Title and author
      \\title{\\addfontfeature{LetterSpace=19.0}\\textsc{#{escape_latex(@config['title'])}}}
      \\newcommand{\\thesubtitle}{#{escape_latex(@config['subtitle'] || '')}}
      \\author{#{escape_latex(metadata['author'] || metadata['editor'] || '')}}
      \\date{}

      % Custom title page with subtitle support
      \\makeatletter
      \\renewcommand{\\maketitle}{%
        \\begin{titlepage}
          \\centering
          \\vspace*{\\fill}
          {\\LARGE\\@title\\par}
          #{@config['subtitle'].present? ? "\\vspace{0.5cm}\n          {\\large\\textit{\\thesubtitle}\\par}" : ""}
          \\vspace{1.5cm}
          {\\normalsize\\@author\\par}
          \\vspace*{\\fill}
        \\end{titlepage}
      }
      \\makeatother

      % Custom commands for critical apparatus
      \\def\\conj{\\textrm{\\textit{conj.}}\\xspace}
      \\def\\vlg{\\textrm{\\textit{G}}\\xspace}
      \\def\\lem{\\textrm{]}\\hskip.5em plus .1em minus .1em\\xspace}
      \\newcommand{\\kk}{\\textrm{°}}
      \\newcommand{\\var}[1]{\\edtext{}{\\Cfootnote{#1}}}

      % Manuscript siglum commands
#{generate_manuscript_commands(manuscripts)}
    LATEX
  end

  def build_biblatex_config(style = nil)
    style ||= "authoryear"

    # Find bibliography files
    bib_dir = Rails.root.join("lib", "bibliography")
    bib_files = Dir.glob(bib_dir.join("*.bib"))

    return "" if bib_files.empty?

    # Use absolute paths so biber can find the files when compiling from tmp directory
    resource_lines = bib_files.map { |f| "\\addbibresource{#{f}}" }.join("\n  ")

    <<~LATEX
      \\usepackage[backend=biber,style=#{style}]{biblatex}
      #{resource_lines}
    LATEX
  end

  # Collect all manuscripts from the work (not just those with readings)
  # This ensures silent manuscripts are also included in the preamble
  def collect_all_manuscripts
    @work.manuscripts.to_a.sort_by(&:id)
  end

  # Reserved LaTeX command names that cannot be used for manuscript sigla
  RESERVED_LATEX_COMMANDS = %w[
    S P L R C O A B D E F G H I J K L M N Q T U V W X Y Z
    a b c d e f g h i j k l m n o p q r s t u v w x y z
    ss SS oe OE ae AE
  ].freeze

  # Get the LaTeX command name for a manuscript, with "ms" prefix if needed
  # This ensures consistency between preamble definitions and body references
  def latex_command_name(manuscript)
    alias_name = manuscript.latex_alias
    return nil if alias_name.blank?

    if RESERVED_LATEX_COMMANDS.include?(alias_name) || alias_name.length <= 2
      "ms#{alias_name}"
    else
      alias_name
    end
  end

  # Format siglum with mathfrak for proper display
  def format_siglum_with_mathfrak(siglum)
    return "" if siglum.blank?

    if siglum.match(/^([A-Za-z]+)(.*)$/)
      letters = $1
      rest = $2

      if rest.blank?
        "$\\mathfrak{#{letters}}$"
      elsif rest.start_with?("_")
        subscript_content = rest[1..].gsub("_", "\\_")
        "$\\mathfrak{#{letters}}_{\\mathrm{#{subscript_content}}}$"
      else
        subscript_content = rest.gsub("_", "\\_")
        "$\\mathfrak{#{letters}}_{#{subscript_content}}$"
      end
    else
      escape_latex(siglum)
    end
  end

  def generate_manuscript_commands(manuscripts)
    return "" if manuscripts.empty?

    manuscripts.map do |manuscript|
      command_name = latex_command_name(manuscript)
      next if command_name.blank? || manuscript.siglum.blank?

      display_text = format_siglum_with_mathfrak(manuscript.siglum)
      "      \\newcommand{\\#{command_name}}{#{display_text}\\xspace}"
    end.compact.join("\n")
  end

  def generate_frontmatter(section)
    case section["content"]
    when "title_page"
      "\\maketitle"
    when "toc"
      "\\tableofcontents"
    when "dedication"
      dedication = section["text"] || ""
      "\\begin{center}\\vspace*{2cm}\\textit{#{escape_latex(dedication)}}\\end{center}\\clearpage"
    else
      ""
    end
  end

  def generate_main_section(section)
    parts = []

    # Add chapter title for the main section
    if section["title"].present?
      parts << "\\chapter{#{escape_latex(section['title'])}}"
    end

    # Export the collation
    parts << export_main_collation

    parts.join("\n\n")
  end

  def generate_backmatter(section)
    case section["content"]
    when "bibliography"
      <<~LATEX
        \\section*{Notes}
        \\setlength{\\parindent}{0pt}
        \\doendnotes{B}

        \\printbibliography
      LATEX
    when "indices"
      "% Indices placeholder"
    else
      ""
    end
  end

  def compile_latex_to_pdf(tex_path, output_dir)
    # Change to output directory for compilation
    Dir.chdir(output_dir) do
      tex_filename = File.basename(tex_path)

      # Run xelatex 4 times with biber in between
      2.times do
        system("xelatex", "-interaction=nonstopmode", tex_filename,
               out: File::NULL, err: File::NULL)
      end

      # Run biber for bibliography
      base_name = File.basename(tex_filename, ".tex")
      system("biber", base_name, out: File::NULL, err: File::NULL)

      # Final xelatex passes
      2.times do
        system("xelatex", "-interaction=nonstopmode", tex_filename,
               out: File::NULL, err: File::NULL)
      end

      # Clean up auxiliary files
      cleanup_auxiliary_files(base_name)
    end
  end

  def cleanup_auxiliary_files(base_name)
    aux_extensions = %w[.aux .log .out .toc .bbl .bcf .blg .run.xml .synctex.gz]
    aux_extensions.each do |ext|
      FileUtils.rm_f("#{base_name}#{ext}")
    end
  end

  def escape_latex(text)
    return "" if text.blank?

    text.to_s
      .gsub("\\", "\\textbackslash{}")
      .gsub(/([&%$#_{}])/, '\\\\\1')
      .gsub("~", "\\textasciitilde{}")
      .gsub("^", "\\textasciicircum{}")
  end

  def log_info(message)
    @logs << { level: :info, message: message }
    Rails.logger.info("[BookCompiler] #{message}")
  end

  def log_warn(message)
    @logs << { level: :warn, message: message }
    Rails.logger.warn("[BookCompiler] #{message}")
  end

  def log_error(message)
    @logs << { level: :error, message: message }
    Rails.logger.error("[BookCompiler] #{message}")
  end
end
