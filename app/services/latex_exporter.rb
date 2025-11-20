# Service to export Works, Lines, or arrays of Lines to reledmac-based LaTeX
# Supports merging critical apparatus from both line.readings and critical_apparatus_data
class LatexExporter
  attr_reader :logs

  # Initialize with a Work, array of Lines, or single Line
  # @param exportable [Work, Line, Array<Line>] The object(s) to export
  # @param options [Hash] Export options
  def initialize(exportable, options = {})
    @exportable = exportable
    @options = default_options.merge(options)
    @logs = []
    @transliteration_service = TransliterationService.new
    @markdown_converter = MarkdownToLatexConverter.new
  end

  # Main export method
  # @return [String] LaTeX formatted text
  def export
    case @exportable
    when Work
      export_work(@exportable)
    when Array, ActiveRecord::Relation
      export_lines(@exportable)
    when Line
      export_line(@exportable)
    else
      raise ArgumentError, "Invalid exportable type: #{@exportable.class}"
    end
  end

  private

  def default_options
    {
      script: :iast,                  # :devanagari, :iast, :sharada
      include_apparatus: true,        # Include critical apparatus
      include_notes: true,            # Include editorial notes
      include_morphology: false,      # Include morphological annotations
      include_translations: false,    # Include translations
      numbering_style: :locus,        # :locus, :sequential, :none
      apparatus_position: :footnote,  # :footnote, :endnote, :margin
      include_preamble: true,         # Include document preamble
      include_postamble: true         # Include document postamble
    }
  end

  def export_work(work)
    latex = []

    # Collect all manuscript sigla for command definitions
    sigla = collect_all_sigla(work.lines)

    latex << preamble(sigla) if @options[:include_preamble]
    latex << work_header(work)
    latex << "\\beginnumbering"

    work.lines.order(:id).each do |line|
      latex << format_line(line)
    end

    latex << "\\endnumbering"
    latex << postamble if @options[:include_postamble]
    latex.compact.join("\n\n")
  end

  def export_lines(lines)
    latex = []

    # Collect all manuscript sigla for command definitions
    sigla = collect_all_sigla(lines)

    latex << preamble(sigla) if @options[:include_preamble]
    latex << "\\beginnumbering"

    lines.each do |line|
      latex << format_line(line)
    end

    latex << "\\endnumbering"
    latex << postamble if @options[:include_postamble]
    latex.compact.join("\n\n")
  end

  def export_line(line)
    latex = []

    # Collect all manuscript sigla for command definitions
    sigla = collect_all_sigla([ line ])

    latex << preamble(sigla) if @options[:include_preamble]
    latex << "\\beginnumbering"
    latex << format_line(line)
    latex << "\\endnumbering"
    latex << postamble if @options[:include_postamble]
    latex.compact.join("\n\n")
  end

  def preamble(sigla = [])
    manuscript_commands = generate_manuscript_commands(sigla)

    <<~LATEX.strip
      \\documentclass{article}
      \\usepackage[nofamiliar,series]{reledmac}
      \\usepackage{fontspec}
      \\usepackage{polyglossia}
      \\setdefaultlanguage{english}
      \\setotherlanguage{sanskrit}

      % Sanskrit font setup
      \\newfontfamily\\devanagarifont{Noto Sans Devanagari}[Script=Devanagari]

      % Custom commands for critical apparatus
      \\def\\conj{\\textrm{\\textit{conj.}}\\xspace}
      \\def\\vlg{\\textrm{\\textit{vlg.}}\\xspace}
      \\def\\lem{\\thinspace\\textrm{]\\kern-.2475em]}\\hskip.5em plus .1em minus .1em\\xspace}
      \\newcommand{\\kk}{\\textrm{°}}

      % Manuscript siglum commands
#{manuscript_commands}

      \\begin{document}
    LATEX
  end

  def work_header(work)
    <<~LATEX.strip
      \\section*{#{escape_latex(work.name)}}
    LATEX
  end

  def format_line(line)
    text = get_line_text(line)
    parts = []

    # Start numbered line
    parts << "\\pstart"

    # Line number/reference
    if @options[:numbering_style] != :none && line.locus.present?
      parts << "  #{format_line_number(line)}"
    end

    # Main text with embedded critical apparatus
    if @options[:include_apparatus]
      parts << "  #{format_text_with_apparatus(line, text)}"
    else
      parts << "  #{format_text(text)}"
    end

    # Translation footnote
    if @options[:include_translations] && line.translation_en.present?
      parts << "  \\footnoteB{#{escape_latex(line.translation_en)}}"
    end

    # Editorial notes from readings as footnotes
    if @options[:include_notes]
      line.readings.each do |reading|
        if reading.editorial_notes.present?
          notes_latex = @markdown_converter.convert(reading.editorial_notes)
          parts << "  \\footnoteB{#{notes_latex}}" if notes_latex.present?
        end
      end
    end

    # Critical apparatus notes as footnotes (from line.critical_apparatus)
    if @options[:include_notes] && line.critical_apparatus.present?
      notes_latex = @markdown_converter.convert(line.critical_apparatus)
      parts << "  \\footnoteB{#{notes_latex}}" if notes_latex.present?
    end

    parts << "\\pend"

    parts.join("\n")
  end

  def get_line_text(line)
    case @options[:script]
    when :devanagari
      line.raw_line
    when :iast
      line.iast || transliterate_to_iast(line.raw_line)
    when :sharada
      line.sharada || transliterate_to_sharada(line.raw_line)
    else
      line.raw_line
    end
  end

  def format_line_number(line)
    "\\ledsidenote{#{escape_latex(line.locus)}}"
  end

  def format_text(text)
    case @options[:script]
    when :devanagari
      "{\\devanagarifont #{escape_latex(text)}}"
    else
      escape_latex(text)
    end
  end

  # Format text with inline critical apparatus using \var{} commands
  def format_text_with_apparatus(line, text)
    # Build apparatus from both readings and critical_apparatus_data
    apparatus = build_merged_apparatus(line)

    # If no apparatus, just return formatted text
    return format_text(text) if apparatus.empty?

    # Insert \var{} commands into the text
    result = format_text(text)

    apparatus.each do |lemma, variants|
      lemma_escaped = Regexp.escape(lemma)
      variant_text = format_variants(variants)

      # Replace lemma with \var{lemma\kk\lem variants}
      result = result.gsub(/#{lemma_escaped}/, "#{lemma}\\var{#{lemma}#{variant_text}}")
    end

    result
  end

  # Build merged critical apparatus from readings and critical_apparatus_data
  # @return [Hash] Hash of lemma => variants
  def build_merged_apparatus(line)
    apparatus = {}

    # Step 1: Process line.readings (primary traceable source)
    if line.readings.any?
      apparatus.merge!(build_apparatus_from_readings(line.readings))
    end

    # Step 2: Merge/append from critical_apparatus_data (ad-hoc external sources)
    if line.critical_apparatus_data.present?
      apparatus.merge!(build_apparatus_from_jsonb(line.critical_apparatus_data)) do |_key, readings_variants, jsonb_variants|
        # Merge variants for the same lemma
        readings_variants + jsonb_variants
      end
    end

    apparatus
  end

  # Build apparatus from line.readings
  # @return [Hash] Hash of lemma_text => array of variant hashes
  def build_apparatus_from_readings(readings)
    apparatus = {}

    # Group readings by lemma_text and lemma_occurrence
    readings.group_by { |r| [ r.lemma_text, r.lemma_occurrence ] }.each do |(lemma_text, _occurrence), grouped_readings|
      # Separate readings into supporters and variants
      # lemma_text = the adopted/vulgate reading (appears in main text)
      # reading_text = what the manuscript actually says
      supporting_mss = []
      variant_readings = []

      grouped_readings.each do |reading|
        if reading.reading_text == reading.lemma_text
          # This manuscript supports the adopted reading (lemma)
          supporting_mss << reading
        else
          # This manuscript has a variant reading
          variant_readings << reading
        end
      end

      # Only create apparatus entry if there are variants
      next if variant_readings.empty?

      variants = []

      # Add adopted reading with its supporting manuscript sigla
      if supporting_mss.any?
        # List all manuscripts that support the lemma
        supporting_sigla = supporting_mss.map { |r| format_siglum(r) }.join(", ")
        variants << {
          text: lemma_text,
          sigla: supporting_sigla,
          type: :lemma
        }
      else
        # No manuscripts support the lemma - mark as vulgate
        variants << {
          text: lemma_text,
          sigla: "vlg",
          type: :lemma
        }
      end

      # Add variant readings
      variant_readings.each do |reading|
        variants << {
          text: reading.reading_text,
          sigla: format_siglum(reading),
          type: :variant
        }
      end

      apparatus[lemma_text] = variants
    end

    apparatus
  end

  # Build apparatus from critical_apparatus_data JSONB
  # @return [Hash] Hash of lemma_text => array of variant hashes
  def build_apparatus_from_jsonb(data)
    apparatus = {}
    return apparatus unless data.is_a?(Hash)

    lemma = data.dig("lemma", @options[:script].to_s) || data.dig("lemma", "iast") || data.dig("lemma", "devanagari")
    return apparatus unless lemma

    variants_data = data["variants"] || []
    variants = []

    variants_data.each do |variant|
      reading_text = variant.dig("reading", @options[:script].to_s) ||
                     variant.dig("reading", "iast") ||
                     variant.dig("reading", "devanagari")
      next unless reading_text

      # Determine the type (conjecture, external source, etc.)
      source_label = variant.dig("source", "label")
      type = case source_label
      when /conj/i
               :conjecture
      else
               :external
      end

      sigla = variant.dig("source", "siglum") || source_label

      variants << {
        text: reading_text,
        sigla: sigla,
        type: type
      }
    end

    apparatus[lemma] = variants if variants.any?
    apparatus
  end

  # Collect all unique manuscript sigla from lines for command generation
  def collect_all_sigla(lines)
    sigla = Set.new

    lines.each do |line|
      # Collect from readings
      line.readings.each do |reading|
        sigla.add(sanitize_siglum(reading.siglum))
      end

      # Collect from critical_apparatus_data
      if line.critical_apparatus_data.present?
        variants = line.critical_apparatus_data["variants"] || []
        variants.each do |variant|
          siglum = variant.dig("source", "siglum") || variant.dig("source", "label")
          sigla.add(sanitize_siglum(siglum)) if siglum.present?
        end
      end
    end

    sigla.to_a.sort
  end

  # Generate LaTeX command definitions for manuscript sigla
  # Converts siglum to command like \None, \Ntwo, etc.
  def generate_manuscript_commands(sigla)
    return "" if sigla.empty?

    commands = sigla.map do |siglum|
      command_name = siglum_to_command_name(siglum)
      display_text = siglum_to_display_text(siglum)
      "      \\newcommand\\#{command_name}{#{display_text}}"
    end

    commands.join("\n")
  end

  # Convert siglum to LaTeX command name (e.g., "1" => "None", "2" => "Ntwo")
  def siglum_to_command_name(siglum)
    # Map common patterns
    case siglum.downcase
    when "1"
      "None"
    when "2"
      "Ntwo"
    when "3"
      "Nthree"
    when "4"
      "Nfour"
    when "5"
      "Nfive"
    else
      # For other sigla, use N + alphanumeric version
      "N#{siglum.gsub(/[^a-zA-Z0-9]/, '')}"
    end
  end

  # Convert siglum to display text with subscript formatting
  def siglum_to_display_text(siglum)
    # Extract base and subscript (e.g., "N1" => "N", "1")
    if siglum =~ /^([A-Z]+)(\d+)$/i
      base = $1.upcase
      subscript = $2
      "\\textrm{\\textsc{#{base}\\lower.2em\\hbox{\\scriptsize{\\textsc{#{subscript}}}}}}"
    elsif siglum =~ /^(\d+)$/
      # Just a number - use N as base
      subscript = $1
      "\\textrm{\\textsc{N\\lower.2em\\hbox{\\scriptsize{\\textsc{#{subscript}}}}}}"
    else
      # Complex siglum - just use textsc
      "\\textrm{\\textsc{#{siglum}}}"
    end
  end

  # Format siglum for a reading
  def format_siglum(reading)
    base = reading.siglum
    certainty = reading.certainty_symbol

    "#{base}#{certainty}"
  end

  # Format variants into LaTeX critical apparatus notation
  # Expected format: \kk\lem \vlg, variant1\kk\ \N617
  def format_variants(variants)
    parts = []

    # Find the lemma variant (base reading)
    lemma_variant = variants.find { |v| v[:type] == :lemma }

    if lemma_variant
      # Format the lemma's sigla
      sigla_formatted = format_siglum_for_apparatus(lemma_variant[:sigla])
      parts << "\\kk\\lem #{sigla_formatted}"
    end

    # Add other variants
    variants.reject { |v| v[:type] == :lemma }.each do |variant|
      variant_text = escape_latex(variant[:text])
      sigla_formatted = format_siglum_for_apparatus(variant[:sigla])

      case variant[:type]
      when :conjecture
        parts << "#{variant_text} \\conj"
      else
        parts << "#{variant_text}\\kk\\ #{sigla_formatted}"
      end
    end

    parts.join(", ")
  end

  # Format siglum for apparatus - handles special sigla like vlg, conj
  def format_siglum_for_apparatus(sigla)
    case sigla.to_s.downcase
    when "vlg", "vulg", "vg"
      "\\vlg"
    when "conj", "conj."
      "\\conj"
    else
      # Regular manuscript siglum - use command
      "\\N#{sanitize_siglum(sigla)}"
    end
  end

  # Sanitize siglum for use in LaTeX command names
  # Remove special characters, spaces, etc.
  def sanitize_siglum(siglum)
    siglum.to_s.gsub(/[^a-zA-Z0-9]/, "")
  end

  # Escape special LaTeX characters
  def escape_latex(text)
    return "" if text.nil?

    text.to_s
        .gsub("\\", "\\textbackslash{}")
        .gsub("&", "\\&")
        .gsub("%", "\\%")
        .gsub("$", "\\$")
        .gsub("#", "\\#")
        .gsub("_", "\\_")
        .gsub("{", "\\{")
        .gsub("}", "\\}")
        .gsub("~", "\\textasciitilde{}")
        .gsub("^", "\\textasciicircum{}")
  end

  def transliterate_to_iast(text)
    return text unless @transliteration_service.healthy?
    @transliteration_service.transliterate(text, from: "Devanagari", to: "IAST")
  rescue TransliterationService::TransliterationError => e
    log_warn("Failed to transliterate to IAST: #{e.message}")
    text
  end

  def transliterate_to_sharada(text)
    return text unless @transliteration_service.healthy?
    @transliteration_service.transliterate(text, from: "Devanagari", to: "Sharada")
  rescue TransliterationService::TransliterationError => e
    log_warn("Failed to transliterate to Sharada: #{e.message}")
    text
  end

  def postamble
    <<~LATEX.strip
      \\end{document}
    LATEX
  end

  def log_info(message)
    @logs << { level: :info, message: message }
    Rails.logger.info(message)
  end

  def log_warn(message)
    @logs << { level: :warn, message: message }
    Rails.logger.warn(message)
  end

  def log_error(message)
    @logs << { level: :error, message: message }
    Rails.logger.error(message)
  end
end
