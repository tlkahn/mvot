# Service to export Works, Lines, or arrays of Lines to reledmac-based LaTeX
# Supports merging critical apparatus from both line.readings and critical_apparatus_data
class LatexExporter
  attr_reader :logs

  # Unicode character to TeX macro mapping
  # Applied after NFC normalization in escape_latex
  UNICODE_TO_TEX = {
    # Arrows (textual / logical)
    "→" => "\\ensuremath{\\rightarrow}",
    "←" => "\\ensuremath{\\leftarrow}",
    "↔" => "\\ensuremath{\\leftrightarrow}",
    "⇒" => "\\ensuremath{\\Rightarrow}",
    "⇐" => "\\ensuremath{\\Leftarrow}",
    "⇔" => "\\ensuremath{\\Leftrightarrow}",
    "⟶" => "\\ensuremath{\\longrightarrow}",
    "⟵" => "\\ensuremath{\\longleftarrow}",
    "⟷" => "\\ensuremath{\\longleftrightarrow}",
    "↦" => "\\ensuremath{\\mapsto}",

    # Relations / comparison
    "≥" => "\\ensuremath{\\geq}",
    "≤" => "\\ensuremath{\\leq}",
    "≠" => "\\ensuremath{\\neq}",
    "≈" => "\\ensuremath{\\approx}",
    "≃" => "\\ensuremath{\\simeq}",
    "≅" => "\\ensuremath{\\cong}",

    # Basic arithmetic and signs
    "×" => "\\ensuremath{\\times}",
    "÷" => "\\ensuremath{\\div}",
    "±" => "\\ensuremath{\\pm}",
    "∓" => "\\ensuremath{\\mp}",
    "·" => "\\ensuremath{\\cdot}",

    # Ellipses
    "…" => "\\dots{}",
    "⋯" => "\\cdots{}",

    # Angle brackets (often in apparatus notation)
    "⟨" => "\\ensuremath{\\langle}",
    "⟩" => "\\ensuremath{\\rangle}",

    # Bullets and list-ish symbols
    "•" => "\\textbullet{}",
    "◦" => "\\textopenbullet{}",

    # Dashes – use TeX's ligatures
    "–" => "--",
    "—" => "---",

    # Quotation marks (TeX-style)
    "\u201C" => "``",   # "
    "\u201D" => "''",   # "
    "\u2018" => "`",    # '
    "\u2019" => "'",    # '

    # Guillemets
    "«" => "\\guillemotleft{}",
    "»" => "\\guillemotright{}",

    # Degrees and primes (for folio/line notation etc.)
    "°" => "\\textdegree{}",
    "′" => "\\ensuremath{'}",
    "″" => "\\ensuremath{''}",

    # Section / paragraph marks, daggers (common in apparatus)
    "§" => "\\S{}",
    "¶" => "\\P{}",
    "†" => "\\textdagger{}",
    "‡" => "\\textdaggerdbl{}"
  }.freeze

  # Regex pattern for Unicode characters that need TeX conversion
  UNICODE_TO_TEX_PATTERN = Regexp.union(UNICODE_TO_TEX.keys).freeze

  # Initialize with a Work, array of Lines, or single Line
  # @param exportable [Work, Line, Array<Line>] The object(s) to export
  # @param options [Hash] Export options
  def initialize(exportable, options = {})
    @exportable = exportable
    @options = default_options.merge(options)
    @logs = []
    @transliteration_service = TransliterationService.new

    # Load bibliography if enabled
    @bibliography = load_bibliography if @options[:include_bibliography]

    # Initialize markdown converter with bibliography for citation processing
    @markdown_converter = MarkdownToLatexConverter.new(
      script: @options[:script],
      bibliography: @bibliography
    )

    # Determine if work is single-chapter (for verse numbering format)
    @single_chapter = determine_single_chapter

    # Initialize family resolver for stemma-based sigla grouping
    @family_resolver = load_family_resolver if @options[:use_family_sigla]
  end

  # Check if the exportable is a single-chapter work
  # Single-chapter: all lines have same chapter prefix (e.g., all "1.x")
  def determine_single_chapter
    lines = case @exportable
    when Work then @exportable.lines
    when Array, ActiveRecord::Relation then @exportable
    when Line then [ @exportable ]
    else []
    end

    return true if lines.empty?

    # Extract chapter prefixes from locus values
    chapters = lines.map do |line|
      next nil if line.locus.blank?
      # Extract chapter number: "1.23" -> "1", "VBT 1.23" -> "1"
      if line.locus =~ /(\d+)\.\d+/
        $1
      else
        nil
      end
    end.compact.uniq

    # Single chapter if all lines have same chapter or no chapter prefix
    chapters.length <= 1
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
      numbering_style: :none,        # :locus, :sequential, :none
      apparatus_position: :footnote,  # :footnote, :endnote, :margin
      apparatus_style: :full,         # :variants_only (only dissenters), :full (include vlg/silent/supporters)
      consolidate_endnotes: true,     # Consolidate all endnotes per verse into single B-series note with \sectiondivider
      include_locus_in_endnotes: false, # Include verse locus (number) in endnote headers (default: hidden)
      include_preamble: true,         # Include document preamble
      include_postamble: true,        # Include document postamble
      max_line_id: nil,               # ID of the last line to include, in text order (nil = all lines)
      title: nil,                     # Custom document title (nil = use work name)
      author: nil,                    # Custom author name (nil = use "Anonymous")
      include_bibliography: true,     # Include bibliography support (biblatex)
      bibliography_style: :authoryear, # Biblatex style: :authoryear, :numeric, :verbose
      print_bibliography: true,       # Print bibliography at end of document
      use_family_sigla: false         # Use stemma family sigla (α, β, γ) instead of individual MSS
    }
  end

  def export_work(work)
    latex = []

    # Eager load associations to avoid N+1 queries
    lines = work.lines.in_text_order.includes(originals: :items, readings: :manuscript)

    # Filter lines by max_line_id if specified
    if @options[:max_line_id].present? && @options[:max_line_id] > 0
      last_line = work.lines.find_by(id: @options[:max_line_id])
      lines = last_line ? lines.up_to(last_line) : lines.where("#{Line::POSITION} <= ?", @options[:max_line_id])
    end

    # Collect all manuscripts for command definitions
    manuscripts = collect_all_manuscripts(lines)

    latex << preamble(manuscripts, work) if @options[:include_preamble]
    latex << "\\beginnumbering"

    lines.each do |line|
      latex << format_line(line)
    end

    latex << "\\endnumbering"
    latex << postamble if @options[:include_postamble]
    latex.compact.join("\n\n")
  end

  def export_lines(lines)
    latex = []

    # Eager load associations to avoid N+1 queries
    lines = lines.includes(originals: :items, readings: :manuscript) if lines.respond_to?(:includes)

    # Collect all manuscripts for command definitions
    manuscripts = collect_all_manuscripts(lines)

    # Get work from first line (all lines should belong to the same work)
    work = lines.first&.work

    latex << preamble(manuscripts, work) if @options[:include_preamble]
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

    # Collect all manuscripts for command definitions
    manuscripts = collect_all_manuscripts([ line ])

    latex << preamble(manuscripts, line.work) if @options[:include_preamble]
    latex << "\\beginnumbering"
    latex << format_line(line)
    latex << "\\endnumbering"
    latex << postamble if @options[:include_postamble]
    latex.compact.join("\n\n")
  end

  def preamble(manuscripts = [], work = nil)
    manuscript_commands = generate_manuscript_commands(manuscripts)
    work_name = work&.name || "Untitled Work"

    # Use custom title and author if provided in options
    document_title = @options[:title] || work_name
    document_author = @options[:author] || "[...]"

    # Build biblatex configuration if enabled
    biblatex_config = build_biblatex_config

    <<~LATEX.strip
      \\documentclass{article}
      \\usepackage[nofamiliar,series]{reledmac}
      \\usepackage{fontspec}
      \\usepackage{polyglossia}
      \\usepackage{fancyhdr}
      \\usepackage{xspace}
      \\usepackage{hyperref}
      \\usepackage[vskip=0pt,leftmargin=1em,rightmargin=0pt]{quoting}
      \\usepackage{amsmath,amssymb}
      \\usepackage{textcomp}
      \\usepackage{longtable}
      \\usepackage{graphicx}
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
      \\setlength{\\itemsep}{0pt}\\setlength{\\parskip}{0pt}}#{'      '}

      \\usepackage{adforn} % ornaments package

      % Section divider: subtle separator between notes from the same verse
      % Uses three spaced asterisks as a simple asterism
      \\newcommand{\\sectiondivider}{%
        \\par\\smallskip
        \\begin{center}
          *\\enspace*\\enspace*
        \\end{center}
        \\smallskip\\par
      }#{'      '}

      % Verse divider: more prominent separator between different verses' notes
      % Uses a thin rule with small ornaments
      \\newcommand{\\versedivider}{%
        \\par\\bigskip
        \\begin{center}
          \\rule{0.15\\textwidth}{0.4pt}\\quad\\adforn{36}\\quad\\rule{0.15\\textwidth}{0.4pt}
        \\end{center}
        \\bigskip\\par
      }#{'      '}

      % Footnote/endnote configuration
      % A-series: testimonia (footnotes, above critical apparatus)
      % B-series: editorial notes (endnotes) - uses \\Bendnote commands
      % C-series: critical apparatus (footnotes)
      % D-series: manuscript deficiencies - lac/om (footnotes)
      % E-series: paratextual notes - inc/rubric (footnotes)
      \\Xarrangement[B]{paragraph}

      % Lemma separator configuration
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
          \\textsc{#{escape_latex(work_name)}}}
      \\fancyhead[CO]{\\addfontfeature{LetterSpace=13.0}\\textsc{#{escape_latex(work_name)}}}
      \\renewcommand{\\headrulewidth}{0pt}
      \\renewcommand{\\footrulewidth}{0pt}

      % Add the document title
      \\title{\\addfontfeature{LetterSpace=19.0}\\textsc{#{escape_latex(document_title)}}}
      \\author{#{escape_latex(document_author)}}
      \\date{}

      % Custom commands for critical apparatus
      \\def\\conj{\\textrm{\\textit{conj.}}\\xspace}
      \\def\\vlg{\\textrm{\\textit{G}}\\xspace}
      \\def\\lem{\\textrm{]}\\hskip.5em plus .1em minus .1em\\xspace}
      \\newcommand{\\kk}{\\textrm{°}}
      \\newcommand{\\var}[1]{\\edtext{}{\\Cfootnote{#1}}}

      % Manuscript siglum commands
#{manuscript_commands}

      \\begin{document}
      \\maketitle
    LATEX
  end

  def format_line(line)
    text = get_line_text(line)
    parts = []
    # Collect endnote content by source type for consolidation
    endnote_sources = {
      translations: [],
      readings: [],
      critical_apparatus: [],
      items: []
    }

    # Start numbered line
    parts << "\\pstart"

    # Line number/reference
    if @options[:numbering_style] != :none && line.locus.present?
      parts << "  #{format_line_number(line)}"
    end

    # Main text with embedded critical apparatus
    # No leading spaces - ledsidenote ends with % to eat newline
    if @options[:include_apparatus]
      parts << format_text_with_apparatus(line, text, line.locus)
    else
      parts << format_text(text, line.locus)
    end

    # Translation endnote (split by --- for multiple sections)
    # Uses B-series which is configured as endnotes
    # Testimonia patterns (word cf: reference) are extracted as A-series footnotes
    if @options[:include_translations] && line.translation_en.present?
      translation_sections = line.translation_en.split(/^---\s*$/m).map(&:strip).reject(&:empty?)

      if translation_sections.any?
        # First section is the translation (not checked for testimonia)
        translation_latex = sanitize_for_footnote(@markdown_converter.convert(translation_sections.first, for_footnote: true))
        if translation_latex.present?
          add_endnote(parts, endnote_sources, :translations, "tr: #{translation_latex}")
        end

        # Remaining sections are editorial notes - check for testimonia patterns
        translation_sections[1..].each do |section|
          process_note_with_testimonia(parts, endnote_sources, :translations, section)
        end
      end
    end

    # Editorial notes from readings as endnotes (B-series)
    # Testimonia patterns (word cf: reference) are extracted as A-series footnotes
    if @options[:include_notes]
      line.readings.sort_by(&:id).each do |reading|
        if reading.editorial_notes.present?
          # Check for testimonia patterns in reading notes
          process_note_with_testimonia(
            parts,
            endnote_sources,
            :readings,
            reading.editorial_notes,
            prefix: "#{escape_latex(reading.reading_text)} (#{format_siglum_with_mathfrak(reading.manuscript.siglum)})"
          )
        end
      end
    end

    # Critical apparatus notes as endnotes (B-series, from line.critical_apparatus)
    # Testimonia patterns (word cf: reference) are extracted as A-series footnotes
    if @options[:include_notes] && line.critical_apparatus.present?
      process_note_with_testimonia(parts, endnote_sources, :critical_apparatus, line.critical_apparatus)
    end

    # Item/word notes as editorial notes (from item.notes)
    # Testimonia (testt field) are separated into A-series footnotes (above critical apparatus)
    # Editorial notes go into B-series endnotes
    if @options[:include_notes]
      line.originals.each do |original|
        original.items.each do |item|
          if item.notes.present?
            frontmatter, note_content = parse_item_note_frontmatter(item.notes)

            # Determine target text for editorial note
            # Use sv from frontmatter if present, otherwise use item.iast (IAST version of the word)
            # If item.iast is not available, fall back to transliterating original.original
            target_text = if frontmatter && frontmatter["sv"]
              frontmatter["sv"]
            elsif item.iast.present?
              item.iast
            else
              # Fallback: transliterate Devanagari to IAST
              transliterate_to_iast(original.original)
            end

            # Handle testimonials (testt field) - A-series footnotes (above critical apparatus)
            has_testimonials = frontmatter && frontmatter["testt"].present?
            has_content = note_content.present?

            # Testimonia go to A-series (footnotes, above critical apparatus)
            # Use empty \edtext{} to avoid duplicating text in main verse
            # Include lemma reference in the footnote content instead
            if has_testimonials
              testimonials = sanitize_for_footnote(process_manuscript_sigla(escape_latex(frontmatter["testt"])))
              parts << "\\edtext{}{\\Afootnote{#{escape_latex(target_text)}] cf. #{testimonials}}}"
            end

            # Editorial notes go to B-series (endnotes)
            # Use empty \edtext{} to avoid duplicating text in main verse
            # Include lemma reference in the endnote content instead
            if has_content
              notes_latex = sanitize_for_footnote(@markdown_converter.convert(note_content, for_footnote: true))
              if notes_latex.present?
                add_endnote(parts, endnote_sources, :items, "#{escape_latex(target_text)}: #{notes_latex}")
              end
            end
          end
        end
      end
    end

    # Output consolidated endnote if enabled, or individual endnotes were already added
    if @options[:consolidate_endnotes]
      consolidated_content = build_consolidated_endnote(line, endnote_sources)
      if consolidated_content.present?
        # Append \versedivider at the end to separate from next verse's notes
        parts << "\\edtext{}{\\Bendnote{#{consolidated_content}\\versedivider}}"
      end
    end

    parts << "\\pend"

    parts.join("\n")
  end

  # Helper to add endnote content - either consolidates by source or adds immediately based on option
  def add_endnote(parts, endnote_sources, source_type, content)
    return if content.blank?

    if @options[:consolidate_endnotes]
      endnote_sources[source_type] << content
    else
      parts << "\\edtext{}{\\Bendnote{#{content}}}"
    end
  end

  # Build consolidated endnote content from grouped sources
  # Prepends with verse number and final text (with adopted variants applied)
  # Notes within the same source are joined with \sectiondivider
  # Different source groups are also joined with \sectiondivider
  def build_consolidated_endnote(line, endnote_sources)
    source_groups = []

    # Process each source type in order: translations, readings, critical_apparatus, items
    %i[translations readings critical_apparatus items].each do |source_type|
      notes = endnote_sources[source_type]
      next if notes.empty?

      # Join notes from the same source with \sectiondivider
      source_groups << notes.join("\\sectiondivider ")
    end

    return "" if source_groups.empty?

    # Build verse header: locus (bold small caps) and final verse text (italic)
    verse_header = build_verse_header(line)

    # Join all source groups with \sectiondivider, prepended with verse header
    notes_content = source_groups.join("\\sectiondivider ")
    "#{verse_header}#{notes_content}"
  end

  # Build the verse header for endnotes: optional locus and final text with adopted variants
  # Format (with locus): **1.1** *kiṃ vā navātmabhedena...*
  # Format (without locus): *kiṃ vā navātmabhedena...*
  def build_verse_header(line)
    parts = []

    # Locus in bold small caps (optional, controlled by include_locus_in_endnotes)
    if @options[:include_locus_in_endnotes] && line.locus.present?
      parts << "\\textbf{\\textsc{#{escape_latex(line.locus)}}}"
    end

    # Final verse text (with adopted variants) in italics
    final_text = line.text_with_adopted_variants(@options[:script])
    if final_text.present?
      formatted_text = escape_latex(final_text)
      # Wrap in appropriate script font and italics
      styled_text = case @options[:script]
      when :devanagari
                      "{\\devanagarifont #{formatted_text}}"
      when :sharada
                      "\\sharada{#{formatted_text}}"
      else
                      "\\textit{#{formatted_text}}"
      end
      parts << styled_text
    end

    return "" if parts.empty?

    # Join with thin space and add line break after
    # Note: \par cannot be used inside \Bendnote{} - use \mbox{}\\[Xpt] for line breaks
    "#{parts.join('\\enspace')}\\mbox{}\\\\[6pt] "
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
    # Add % at end to eat the newline and prevent extra space before verse text
    "\\ledsidenote{#{escape_latex(line.locus)}}%"
  end

  def format_text(text, locus = nil)
    formatted = format_verse_lines(text, locus)
    wrap_in_script_font(formatted)
  end

  # Wrap text in the appropriate script font command
  def wrap_in_script_font(text)
    case @options[:script]
    when :devanagari
      "{\\devanagarifont #{text}}"
    when :sharada
      "\\sharada{#{text}}"
    else
      text
    end
  end

  # Split verse text on hemistich separators and format as multiple lines
  # Hemistichs are half-verses; in anuṣṭubh meter each hemistich contains two pādas
  # Supports: / | । ॥ // ||
  # Order matters: longer/more specific patterns must come first
  # Uses [0-9०-९१-९] to match both ASCII and Devanagari digits
  HEMISTICH_SEPARATORS = %r{
    \s*(?:
      ॥\s*[0-9०-९]+\s*॥ |  # Double daṇḍa with verse number: ॥1॥ or ॥१॥
      ।।\s*[0-9०-९]+\s*।। | # Alternative double daṇḍa with number
      //\s*[0-9०-९]+\s*// | # Double slash with verse number
      \|\|\s*[0-9०-९]+\s*\|\| | # Double pipe with verse number
      ॥\s*॥         |  # Double daṇḍa pair: ॥ ॥
      ।।            |  # Double single daṇḍa: ।।
      //            |  # Double slash
      \|\|          |  # Double pipe
      ॥             |  # Single double daṇḍa: ॥
      ।             |  # Single daṇḍa: ।
      /(?!/)        |  # Single slash (not followed by another slash)
      \|(?!\|)         # Single pipe (not followed by another pipe)
    )\s*
  }x

  def format_verse_lines(text, locus = nil)
    return escape_latex(text) if text.blank?

    # Split on hemistich separators
    hemistichs = text.split(HEMISTICH_SEPARATORS).map(&:strip).reject(&:empty?)

    # If only one hemistich (no separators found), return as-is
    return escape_latex(text) if hemistichs.length <= 1

    # Format each hemistich with professional philological styling:
    # - All hemistichs left-aligned (no indentation)
    # - Daṇḍa placement (traditional Sanskrit manuscript style):
    #   - Single daṇḍa (।) at hemistich boundaries
    #   - Double daṇḍa with verse number at end: ॥ 23 ॥
    # - Daṇḍas wrapped in Devanagari font for proper rendering in IAST text
    # - Use \\[0.3ex] for subtle vertical spacing between hemistichs
    last_index = hemistichs.length - 1
    formatted_hemistichs = hemistichs.map.with_index do |hemistich, index|
      escaped = escape_latex(hemistich)

      # Determine daṇḍa: double with verse number at end, single at hemistich boundaries
      danda = if index == last_index
                verse_number = extract_verse_number(locus)
                if verse_number.present?
                  " {\\devanagarifont॥} #{verse_number} {\\devanagarifont॥}"
                else
                  " {\\devanagarifont॥}"
                end
      else
                " {\\devanagarifont।}"
      end

      "#{escaped}#{danda}"
    end

    # Join with line breaks - subtle vertical spacing for elegance
    # Add \noindent after line breaks to prevent paragraph indentation on continuation lines
    formatted_hemistichs.join(" \\\\[0.3ex]\n\\noindent ")
  end

  # Extract verse number from locus for display in traditional Sanskrit format
  # For single-chapter works: "1.23" -> "23", "VBT 1.23ab" -> "23ab"
  # For multi-chapter works: returns nil (verse number not shown in ॥ ॥ format)
  def extract_verse_number(locus)
    return nil if locus.blank?
    return nil unless @single_chapter

    # Extract just the verse number (after the last period, or the whole number)
    # "1.23" -> "23", "VBT 1.23ab" -> "23ab", "23" -> "23"
    if locus =~ /\.(\d+[a-z]*)\s*$/i
      $1
    elsif locus =~ /(\d+[a-z]*)\s*$/i
      $1
    else
      nil
    end
  end

  # Apply verse line splitting to already-processed text (after apparatus insertion)
  # This handles the case where apparatus has been inserted and we need to split on hemistichs
  # Adds daṇḍas for professional philological appearance
  def apply_verse_splitting(text, locus = nil)
    return text if text.blank?

    # Split on hemistich separators, but preserve any LaTeX commands
    hemistichs = text.split(HEMISTICH_SEPARATORS).map(&:strip).reject(&:empty?)

    # If only one hemistich (no separators found), return as-is
    return text if hemistichs.length <= 1

    # Add daṇḍas: single at hemistich boundaries, double with verse number at end
    last_index = hemistichs.length - 1
    formatted = hemistichs.map.with_index do |hemistich, index|
      danda = if index == last_index
                verse_number = extract_verse_number(locus)
                if verse_number.present?
                  " {\\devanagarifont॥} #{verse_number} {\\devanagarifont॥}"
                else
                  " {\\devanagarifont॥}"
                end
      else
                " {\\devanagarifont।}"
      end
      "#{hemistich}#{danda}"
    end

    # Join with line breaks - all hemistichs left-aligned
    # Add \noindent after line breaks to prevent paragraph indentation on continuation lines
    formatted.join(" \\\\[0.3ex]\n\\noindent ")
  end

  # Format text with inline critical apparatus using \var{} commands
  def format_text_with_apparatus(line, text, locus = nil)
    # Build apparatus from both readings and critical_apparatus_data
    apparatus = build_merged_apparatus(line)

    # If no apparatus, just return formatted text
    return format_text(text, locus) if apparatus.empty?

    # First escape the text WITHOUT verse splitting (to allow lemma matching)
    result = escape_latex(text)

    # Track positions that are already inside \var{} commands to avoid nesting
    replaced_ranges = []

    # Sort lemmas by length (longest first) to avoid nested replacements
    # This ensures that longer phrases are replaced before their constituent parts
    sorted_apparatus = apparatus.sort_by { |lemma, _| -lemma.length }

    sorted_apparatus.each do |lemma, variants|
      lemma_escaped = Regexp.escape(escape_latex(lemma))
      variant_text = format_variants(variants)

      # Check if there's an adopted variant - if so, the main text should show the adopted reading
      adopted_variant = variants.find { |v| v[:type] == :adopted }
      display_text = adopted_variant ? escape_latex(adopted_variant[:text]) : nil

      # Find the first occurrence of the lemma
      match_data = result.match(/#{lemma_escaped}/)
      next unless match_data

      match_start = match_data.begin(0)
      match_end = match_data.end(0)

      # Skip if this match overlaps with an already-replaced range
      # (i.e., would be inside an existing \var{} command)
      next if replaced_ranges.any? { |range| match_start >= range[:start] && match_start < range[:end] }

      # Perform the replacement
      # If a variant is adopted, show the adopted reading in the main text
      # The \var{} content shows: adopted_reading\lem sigla, original_lemma vlg ..., other_variant sigla
      if display_text
        replacement = "#{display_text}\\var{#{display_text}#{variant_text}}"
      else
        replacement = "#{match_data[0]}\\var{#{match_data[0]}#{variant_text}}"
      end
      result = result[0...match_start] + replacement + result[match_end..]

      # Calculate the position shift caused by this replacement
      original_length = match_end - match_start
      new_length = replacement.length
      shift = new_length - original_length

      # Update all existing ranges that come after this replacement
      # to account for the position shift
      replaced_ranges.each do |range|
        if range[:start] >= match_end
          range[:start] += shift
          range[:end] += shift
        end
      end

      # Track the new range (the entire replacement, which includes the \var{} command)
      replaced_ranges << { start: match_start, end: match_start + replacement.length }
    end

    # Now apply verse splitting to the result (after apparatus insertion)
    result = apply_verse_splitting(result, locus)

    # Finally wrap in the appropriate script font
    wrap_in_script_font(result)
  end

  # Build merged critical apparatus from readings and critical_apparatus_data
  # @return [Hash] Hash of lemma => variants
  def build_merged_apparatus(line)
    apparatus = {}

    # Step 1: Process line.readings (primary traceable source)
    if line.readings.any?
      apparatus.merge!(build_apparatus_from_readings(line.readings.sort_by(&:id), line))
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
  # @param readings [Array<Reading>] The readings to process
  # @param line [Line] The line these readings belong to (used to find all manuscripts in the work)
  # @return [Hash] Hash of lemma_text => array of variant hashes
  def build_apparatus_from_readings(readings, line)
    apparatus = {}

    # Get all manuscripts for this work
    all_manuscripts = line.work.manuscripts.sort_by(&:id)

    # Group readings by lemma_text and lemma_occurrence
    readings.group_by { |r| [ r.lemma_text, r.lemma_occurrence ] }.each do |(lemma_text, occurrence), grouped_readings|
      # Check if there's an adopted variant for this lemma
      adopted_reading_text = line.adopted_reading_for(lemma_text)

      # Separate readings into supporters (of original lemma), adopted, and other variants
      supporting_mss = []
      adopted_readings = []
      variant_readings = []

      grouped_readings.each do |reading|
        if reading.reading_text == reading.lemma_text
          # This manuscript supports the original lemma text
          supporting_mss << reading
        elsif adopted_reading_text && reading.reading_text == adopted_reading_text
          # This manuscript has the adopted variant
          adopted_readings << reading
        else
          # This manuscript has a different variant
          variant_readings << reading
        end
      end

      # Only create apparatus entry if there are variants (or adopted readings)
      next if variant_readings.empty? && adopted_readings.empty?

      # Find manuscripts that have no reading for this lemma/occurrence (silent manuscripts)
      manuscripts_with_readings = grouped_readings.map(&:manuscript)
      silent_manuscripts = all_manuscripts - manuscripts_with_readings

      variants = []

      if adopted_reading_text && adopted_readings.any?
        # When a variant is adopted, restructure the apparatus:
        # 1. Adopted reading comes first (as the new "lemma")
        variants << {
          text: adopted_reading_text,
          readings: adopted_readings,
          type: :adopted
        }

        # 2. Original lemma becomes a variant (with supporters and silent MSS)
        # If no explicit supporters, use vulgate manuscript as fallback
        variants << {
          text: lemma_text,
          readings: supporting_mss.any? ? supporting_mss : nil,
          silent_manuscripts: silent_manuscripts,
          vulgate_manuscript: line.work.vulgate_manuscript,
          type: :original_lemma
        }

        # 3. Other variants
        variant_readings.group_by(&:reading_text).each do |reading_text, readings_with_same_text|
          variants << {
            text: reading_text,
            readings: readings_with_same_text,
            type: :variant
          }
        end
      else
        # No adopted variant - use standard structure
        # If no explicit supporters, use vulgate manuscript as fallback
        variants << {
          text: lemma_text,
          readings: supporting_mss.any? ? supporting_mss : nil,
          silent_manuscripts: silent_manuscripts,
          vulgate_manuscript: line.work.vulgate_manuscript,
          type: :lemma
        }

        # Group variant readings by reading_text to combine identical variants
        variant_readings.group_by(&:reading_text).each do |reading_text, readings_with_same_text|
          variants << {
            text: reading_text,
            readings: readings_with_same_text,
            type: :variant
          }
        end
      end

      apparatus[lemma_text] ||= []
      apparatus[lemma_text].concat(variants)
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

  # Collect all manuscripts from the work for command generation
  # Includes all manuscripts (for silent manuscript support)
  def collect_all_manuscripts(lines)
    manuscripts = Set.new

    lines.each do |line|
      line.work.manuscripts.each do |manuscript|
        manuscripts.add(manuscript)
      end
    end

    manuscripts.to_a.sort_by(&:id)
  end

  # Reserved LaTeX command names that cannot be used for manuscript sigla
  RESERVED_LATEX_COMMANDS = %w[
    S P L R C O A B D E F G H I J K L M N Q T U V W X Y Z
    a b c d e f g h i j k l m n o p q r s t u v w x y z
    ss SS oe OE ae AE
  ].freeze

  # Get the LaTeX command name for a manuscript, with "ms" prefix if needed
  # This ensures consistency between preamble definitions and body references
  # @param manuscript [Manuscript] The manuscript
  # @return [String] The command name (without leading backslash)
  def latex_command_name(manuscript)
    alias_name = manuscript.latex_alias
    return nil if alias_name.blank?

    # Prefix with "ms" if command name is reserved or too short (likely to conflict)
    if RESERVED_LATEX_COMMANDS.include?(alias_name) || alias_name.length <= 2
      "ms#{alias_name}"
    else
      alias_name
    end
  end

  # Generate LaTeX command definitions for manuscripts
  # Uses manuscript.latex_alias and formats siglum with mathfrak
  def generate_manuscript_commands(manuscripts)
    return "" if manuscripts.empty?

    commands = manuscripts.map do |manuscript|
      command_name = latex_command_name(manuscript)
      next if command_name.blank? || manuscript.siglum.blank?

      # Use mathfrak formatting for the siglum display
      display_text = format_siglum_with_mathfrak(manuscript.siglum)
      "      \\newcommand{\\#{command_name}}{#{display_text}\\xspace}"
    end

    commands.compact.join("\n")
  end

  # Format siglum for a reading (returns the raw siglum string with certainty marker)
  def format_siglum(reading)
    base = reading.manuscript.siglum
    certainty = reading.certainty_symbol

    # Add witness type marker if not primary
    case reading.witness_type
    when "corrected"
      base = "#{base}²"  # Superscript 2 indicates correction
    when "marginal"
      base = "#{base}ᵐ"  # Superscript m for marginal
    when "interlinear"
      base = "#{base}ⁱ"  # Superscript i for interlinear
    end

    "#{base}#{certainty}"
  end

  # Format variants into LaTeX critical apparatus notation
  # Expected format depends on apparatus_style:
  #   :variants_only - shows lemma marker (\kk\lem) but no sigla (no vlg/supporters/silent)
  #   :full - shows lemma sigla (vlg/supporters/silent) after the lemma marker
  #
  # When a variant is adopted, the structure changes:
  #   - :adopted type comes first after \lem with its sigla
  #   - :original_lemma type shows the original text as vlg with supporters/silent
  #   - :variant types are other variant readings
  def format_variants(variants)
    parts = []

    # Check if we have an adopted variant (changes the structure)
    adopted_variant = variants.find { |v| v[:type] == :adopted }

    if adopted_variant
      # Adopted variant structure:
      # lemma\lem adopted_reading\kk\ sigla, original_lemma vlg sigla, other_variant\kk\ sigla
      return format_variants_with_adoption(variants, adopted_variant)
    end

    # Standard structure (no adoption)
    # Find the lemma variant (base reading)
    lemma_variant = variants.find { |v| v[:type] == :lemma }

    # Build lemma part
    lemma_part = nil
    if lemma_variant
      if @options[:apparatus_style] == :full
        # Full mode: include lemma sigla (explicit supporters + silent manuscripts)
        sigla_parts = []

        if lemma_variant[:readings]&.any?
          # Format readings using manuscript LaTeX aliases
          sigla_parts << format_readings_for_apparatus(lemma_variant[:readings])
        end

        # Add silent manuscripts (those with no reading for this lemma)
        if lemma_variant[:silent_manuscripts]&.any?
          silent_sigla = format_manuscripts_for_apparatus(lemma_variant[:silent_manuscripts])
          sigla_parts << silent_sigla
        end

        # If no supporters and no silent manuscripts, use vulgate manuscript as fallback
        if sigla_parts.empty? && lemma_variant[:vulgate_manuscript]
          sigla_parts << format_manuscripts_for_apparatus([ lemma_variant[:vulgate_manuscript] ])
        end

        sigla_formatted = sigla_parts.join(" ")
        lemma_part = "\\kk\\lem #{sigla_formatted}"
      else
        # Variants-only mode: just the lemma marker, no sigla
        # Include trailing space so LaTeX doesn't merge \lem with following text
        lemma_part = "\\kk\\lem "
      end
    end

    # Build variant parts (always included regardless of apparatus_style)
    variant_parts = []
    variants.reject { |v| v[:type] == :lemma }.each do |variant|
      variant_text = escape_latex(variant[:text])

      case variant[:type]
      when :conjecture
        variant_parts << "#{variant_text} \\conj"
      when :external
        # External source with custom siglum
        sigla_formatted = format_siglum_for_apparatus(variant[:sigla])
        variant_parts << "#{variant_text}\\kk\\ #{sigla_formatted}"
      else
        # Regular variant reading
        if variant[:readings]
          sigla_formatted = format_readings_for_apparatus(variant[:readings])
          variant_parts << "#{variant_text}\\kk\\ #{sigla_formatted}"
        end
      end
    end

    # Join parts: comma between lemma sigla and variants in full mode; no separator in variants_only
    if lemma_part && variant_parts.any?
      if @options[:apparatus_style] == :full
        "#{lemma_part}, #{variant_parts.join(', ')}"
      else
        # In variants_only mode, no separator between lemma marker and variants
        "#{lemma_part}#{variant_parts.join(', ')}"
      end
    elsif lemma_part
      lemma_part
    else
      variant_parts.join(", ")
    end
  end

  # Format variants when a variant has been adopted
  # Structure: \kk\lem sigla, original_lemma vlg sigla, other_variant\kk\ sigla
  # Note: The adopted reading text already appears in the main line and at the start of \var{},
  # so we only need to show the sigla after \lem
  def format_variants_with_adoption(variants, adopted_variant)
    parts = []

    # 1. Lemma marker with sigla for adopted reading (text is already shown before \var{})
    adopted_sigla = if adopted_variant[:readings]&.any?
      format_readings_for_apparatus(adopted_variant[:readings])
    else
      ""
    end
    parts << "\\kk\\lem #{adopted_sigla}"

    # 2. Original lemma with supporters and silent manuscripts
    original_lemma_variant = variants.find { |v| v[:type] == :original_lemma }
    if original_lemma_variant
      original_text = escape_latex(original_lemma_variant[:text])

      sigla_parts = []
      if original_lemma_variant[:readings]&.any?
        sigla_parts << format_readings_for_apparatus(original_lemma_variant[:readings])
      end

      # Add silent manuscripts
      if original_lemma_variant[:silent_manuscripts]&.any?
        silent_sigla = format_manuscripts_for_apparatus(original_lemma_variant[:silent_manuscripts])
        sigla_parts << silent_sigla
      end

      # If no supporters and no silent manuscripts, use vulgate manuscript as fallback
      if sigla_parts.empty? && original_lemma_variant[:vulgate_manuscript]
        sigla_parts << format_manuscripts_for_apparatus([ original_lemma_variant[:vulgate_manuscript] ])
      end

      sigla_formatted = sigla_parts.join(" ")
      parts << "#{original_text} #{sigla_formatted}"
    end

    # 3. Other variants
    variants.select { |v| v[:type] == :variant }.each do |variant|
      variant_text = escape_latex(variant[:text])
      if variant[:readings]&.any?
        sigla_formatted = format_readings_for_apparatus(variant[:readings])
        parts << "#{variant_text}\\kk\\ #{sigla_formatted}"
      end
    end

    parts.join(", ")
  end

  # Format an array of readings into LaTeX sigla
  # If family resolver is active, groups manuscripts into family sigla (α, β, γ, etc.)
  def format_readings_for_apparatus(readings)
    # If family resolver is active, use it to group into families
    if @family_resolver&.valid?
      sigla = readings.map { |r| r.manuscript.siglum }
      family_sigla = @family_resolver.resolve(sigla)
      return family_sigla.map { |f| format_family_siglum(f) }.join(" ")
    end

    # Standard formatting: individual manuscript sigla
    readings.map do |reading|
      manuscript = reading.manuscript
      command_name = latex_command_name(manuscript)

      # Build the full siglum with witness type markers
      base_cmd = "\\#{command_name}"

      # Add witness type marker if not primary
      case reading.witness_type
      when "corrected"
        base_cmd = "#{base_cmd}²"
      when "marginal"
        base_cmd = "#{base_cmd}ᵐ"
      when "interlinear"
        base_cmd = "#{base_cmd}ⁱ"
      end

      # Add certainty marker
      certainty = reading.certainty_symbol
      "#{base_cmd}#{certainty}"
    end.join(" ")
  end

  # Format an array of manuscripts into LaTeX sigla (for silent manuscripts)
  # Unlike format_readings_for_apparatus, this takes Manuscript objects directly
  # and does not include witness type or certainty markers
  # If family resolver is active, groups manuscripts into family sigla
  def format_manuscripts_for_apparatus(manuscripts)
    # If family resolver is active, use it to group into families
    if @family_resolver&.valid?
      sigla = manuscripts.map(&:siglum)
      family_sigla = @family_resolver.resolve(sigla)
      return family_sigla.map { |f| format_family_siglum(f) }.join(" ")
    end

    # Standard formatting: individual manuscript sigla
    manuscripts.map do |manuscript|
      command_name = latex_command_name(manuscript)
      "\\#{command_name}"
    end.join(" ")
  end

  # Format siglum for apparatus - handles special sigla like vlg, conj
  # This is only used for external sources from critical_apparatus_data
  def format_siglum_for_apparatus(sigla)
    case sigla.to_s.downcase
    when "vlg", "vulg", "vg"
      "\\vlg"
    when "conj", "conj."
      "\\conj"
    else
      # For external sources, use mathfrak formatting for letter prefix
      format_siglum_with_mathfrak(sigla)
    end
  end

  # Process manuscript siglum syntax {ms:SIGLUM} in text
  # Converts to mathfrak-formatted LaTeX
  # @param text [String] Text potentially containing {ms:SIGLUM} patterns
  # @return [String] Text with sigla converted to LaTeX mathfrak format
  def process_manuscript_sigla(text)
    return text if text.blank?

    text.gsub(/\{ms:([A-Za-z0-9_]+)\}/) do |_match|
      siglum = $1
      format_siglum_with_mathfrak(siglum)
    end
  end

  # Format a raw siglum string with \mathfrak{} for the leading letter group
  # The first letter group goes in \mathfrak{}, everything after goes in subscript
  # Entire expression is wrapped in $...$ for proper math mode
  # Examples:
  #   S1409 -> $\mathfrak{S}_{1409}$
  #   IM127 -> $\mathfrak{IM}_{127}$
  #   N_A276_14 -> $\mathfrak{N}_{\mathrm{A276\_14}}$
  #   G -> $\mathfrak{G}$
  # @param siglum [String] The raw siglum string
  # @return [String] LaTeX-formatted siglum with mathfrak letters
  def format_siglum_with_mathfrak(siglum)
    return "" if siglum.blank?

    # Match leading letters and the rest
    if siglum.match(/^([A-Za-z]+)(.*)$/)
      letters = $1
      rest = $2

      if rest.blank?
        # No rest, just letters
        "$\\mathfrak{#{letters}}$"
      elsif rest.start_with?("_")
        # Explicit underscore: remove leading underscore and escape remaining underscores for math mode
        # Use \mathrm{} for the subscript content to handle letters properly
        subscript_content = rest[1..].gsub("_", "\\_")
        "$\\mathfrak{#{letters}}_{\\mathrm{#{subscript_content}}}$"
      else
        # Implicit underscore: digits or other characters follow letters directly
        subscript_content = rest.gsub("_", "\\_")
        "$\\mathfrak{#{letters}}_{#{subscript_content}}$"
      end
    else
      # No letters at start, just escape the whole thing
      escape_latex(siglum)
    end
  end

  # Escape special LaTeX characters and convert Unicode symbols to TeX macros
  def escape_latex(text)
    return "" if text.nil?

    # Normalize to NFC to convert decomposed characters (e.g., a + U+0304 combining macron)
    # into precomposed characters (e.g., ā U+0101). This prevents LaTeX "Missing character"
    # warnings for combining characters that fonts may not support.
    result = text.to_s.unicode_normalize(:nfc)

    # Replace Unicode symbols with TeX macros BEFORE escaping special characters
    # (TeX macros contain backslashes that shouldn't be escaped)
    result = result.gsub(UNICODE_TO_TEX_PATTERN) { |ch| UNICODE_TO_TEX[ch] }

    # Escape special LaTeX characters (but not the backslashes we just inserted)
    # We need to be careful not to escape backslashes from our TeX macros
    # Split on our inserted macros, escape each part, then rejoin
    parts = result.split(/(\\[a-zA-Z]+(?:\{[^}]*\})?|\{|\})/)
    parts.map! do |part|
      if part.match?(/^\\[a-zA-Z]/) || part == "{" || part == "}"
        # This is a TeX macro or brace from our Unicode conversion - preserve it
        part
      else
        # This is regular text - escape it
        part.gsub(/\\/, '\textbackslash{}')
            .gsub(/&/, '\\\&')
            .gsub(/%/, '\\\%')
            .gsub(/\$/, '\\\$')
            .gsub(/#/, '\\\#')
            .gsub(/_/, '\\\_')
            .gsub(/~/, '\textasciitilde{}')
            .gsub(/\^/, '\textasciicircum{}')
      end
    end
    parts.join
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

  # Load bibliography from lib/bibliography directory
  # @return [BibliographyParser, nil] Parser with loaded entries, or nil if disabled
  def load_bibliography
    bib_dir = Rails.root.join("lib/bibliography")
    bib_files = Dir.glob(bib_dir.join("*.bib"))

    if bib_files.empty?
      log_info("No bibliography files found in #{bib_dir}")
      return nil
    end

    parser = BibliographyParser.new(bib_files)
    log_info("Loaded #{parser.entries.size} bibliography entries from #{bib_files.size} file(s)")
    parser
  end

  # Build biblatex package configuration for preamble
  # @return [String] LaTeX commands for biblatex setup
  def build_biblatex_config
    return "" unless @options[:include_bibliography]

    bib_dir = Rails.root.join("lib/bibliography")
    bib_files = Dir.glob(bib_dir.join("*.bib"))

    return "" if bib_files.empty?

    style = @options[:bibliography_style] || :authoryear

    lines = []
    lines << "      \\usepackage[style=#{style}, backend=biber]{biblatex}"

    # Add each .bib file as a resource
    bib_files.each do |bib_file|
      # Use absolute path so biber can find the file when compiling from tmp directory
      lines << "      \\addbibresource{#{bib_file}}"
    end

    lines.join("\n")
  end

  def postamble
    parts = []

    # Print B-series endnotes (editorial notes, translations)
    parts << "\\section*{Notes}"
    parts << "\\setlength{\\parindent}{0pt}"
    parts << "\\doendnotes{B}"

    # Print bibliography if enabled and we have bibliography files
    if @options[:include_bibliography] && @options[:print_bibliography] && @bibliography&.any?
      parts << "\\printbibliography"
    end

    parts << "\\end{document}"

    parts.join("\n\n")
  end

  # Load the stemma family resolver for grouping manuscripts into families
  # @return [StemmaFamilyResolver, nil] The resolver, or nil if unavailable
  def load_family_resolver
    resolver = StemmaFamilyResolver.new
    if resolver.valid?
      log_info("Loaded stemma family resolver with #{resolver.families.keys.size} families")
      resolver
    else
      log_warn("Stemma family resolver not available - using individual manuscript sigla")
      nil
    end
  end

  # Format a family siglum for LaTeX output
  # Greek letters are rendered in math mode for proper typesetting
  # @param family [String] The family sigla (α, β, γ, γ¹, γ², δ, etc.)
  # @return [String] LaTeX-formatted siglum
  def format_family_siglum(family)
    case family
    when "α" then "$\\alpha$"
    when "β" then "$\\beta$"
    when "γ" then "$\\gamma$"
    when "γ¹" then "$\\gamma^1$"
    when "γ²" then "$\\gamma^2$"
    when "δ" then "$\\delta$"
    when "ε" then "$\\epsilon$"
    when "ζ" then "$\\zeta$"
    when "η" then "$\\eta$"
    when "θ" then "$\\theta$"
    when "ι" then "$\\iota$"
    when "κ" then "$\\kappa$"
    when "λ" then "$\\lambda$"
    when "μ" then "$\\mu$"
    when "ν" then "$\\nu$"
    when "Ω" then "$\\Omega$"
    else
      # Unknown family - format as individual siglum
      format_siglum_with_mathfrak(family)
    end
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

  # Sanitize content for use inside footnotes/endnotes
  # Converts \par commands to line breaks with vertical space
  # Uses \mbox{} to ensure there's content before the line break
  # @param content [String] The LaTeX content to sanitize
  # @return [String] Sanitized content safe for footnotes/endnotes
  def sanitize_for_footnote(content)
    return "" if content.blank?

    result = content
      .gsub(/\\par\b/, "\\mbox{}\\\\\\\\[2pt] ")   # Convert \par to safe line break
      .gsub(/\n{2,}/, "\\mbox{}\\\\\\\\[2pt] ")    # Convert paragraph breaks to safe line break

    # Remove extra spacing around list environments (they have their own spacing)
    result = result
      .gsub(/\\mbox\{\}\\\\\[2pt\]\s*\\begin\{/, "\\begin{")      # Before \begin{
      .gsub(/\\end\{([^}]+)\}\s*\\mbox\{\}\\\\\[2pt\]/, '\\end{\1}')  # After \end{}

    result.strip
  end

  # Parse frontmatter from item notes (markdown with optional YAML frontmatter)
  # @param notes [String] The markdown notes with optional frontmatter
  # @return [Array<Hash, String>] [frontmatter_hash, content_string]
  def parse_item_note_frontmatter(notes)
    return [ nil, notes ] if notes.blank?

    # Check if content starts with YAML frontmatter
    if notes.strip.start_with?("---")
      parts = notes.split(/^---\s*$/, 3)

      if parts.size >= 2
        # parts[0] is empty, parts[1] is frontmatter, parts[2] is body (if present)
        frontmatter_yaml = parts[1].strip
        content = parts.size >= 3 ? parts[2].strip : ""

        # Parse YAML frontmatter
        begin
          frontmatter = YAML.safe_load(frontmatter_yaml)
          return [ frontmatter, content ]
        rescue => e
          log_warn("Failed to parse item note frontmatter: #{e.message}")
          return [ nil, notes ]
        end
      end
    end

    # No frontmatter found
    [ nil, notes ]
  end

  # Parse testimonia patterns from verse-level notes
  # Matches pattern: "lemma cf: reference" or "lemma cf. reference"
  # A testimonia is a short reference like "navātmakabhedena cf: MVT vv 9.33-34"
  # NOT a long paragraph that happens to contain "cf." in the middle
  # @param note [String] The note content to parse
  # @return [Hash] { testimonia: [{lemma:, reference:}], remaining_text: String }
  def parse_testimonia_from_note(note)
    return { testimonia: [], remaining_text: note } if note.blank?

    testimonia = []
    remaining_lines = []

    # Pattern: "word(s) cf: reference" or "word(s) cf. reference"
    # The lemma must be:
    # - One or more Sanskrit words (Unicode letters, combining marks, hyphens, spaces)
    # - Optionally wrapped in markdown italics (*word*)
    # - NO sentence punctuation (. : ] ) before cf
    # The reference should look like a citation (short, text + numbers)
    #
    # Valid: "navātmakabhedena cf: MVT vv 9.33-34"
    # Valid: "śrīdevī uvāca cf. Source 1.1"
    # Invalid: "The compound follows the pattern:] cf. explanation..."
    #
    # Lemma pattern: words with diacritics, optional markdown italics, no sentence punctuation
    # Reference pattern: relatively short citation (< 100 chars, no multiple sentences)
    testimonia_pattern = /^(\*?[\p{L}\p{M}\s\-]+\*?)\s+cf[:.]\s*(.{1,100})$/i

    # Split note into lines/paragraphs and process each
    note.split(/\n\n+/).each do |paragraph|
      paragraph = paragraph.strip
      next if paragraph.empty?

      # Skip if paragraph is too long to be a testimonia (> 200 chars suggests a full note)
      if paragraph.length > 200
        remaining_lines << paragraph
        next
      end

      # Skip if paragraph contains sentence-ending punctuation before "cf"
      # This catches cases like "follows the pattern:] cf." or "The compound. cf."
      before_cf = paragraph.split(/\s+cf[:.]/i, 2).first
      if before_cf&.match?(/[.:;\]\)]\s*$/)
        remaining_lines << paragraph
        next
      end

      match = paragraph.match(testimonia_pattern)
      if match
        lemma = match[1].strip
        reference = match[2].strip

        # Additional validation: lemma should be word-like, not a sentence
        # Reject if lemma contains multiple sentence-like patterns
        if lemma.present? && !lemma.match?(/[.:;]\s/) && lemma.length < 80
          testimonia << { lemma: lemma, reference: reference }
        else
          remaining_lines << paragraph
        end
      else
        remaining_lines << paragraph
      end
    end

    {
      testimonia: testimonia,
      remaining_text: remaining_lines.join("\n\n")
    }
  end

  # Process a note section, extracting different note types to appropriate footnote series:
  # - A-series: testimonia (parallel passage references)
  # - D-series: manuscript deficiencies (lac, om)
  # - E-series: paratextual notes (inc, rubric)
  # - B-series: remaining editorial notes (endnotes)
  #
  # @param parts [Array] The parts array to add footnotes to
  # @param endnote_sources [Hash] The endnote sources hash for consolidated endnotes
  # @param source_type [Symbol] The source type for endnotes (:translations, :readings, :critical_apparatus)
  # @param note_content [String] The note content to process
  # @param prefix [String, nil] Optional prefix for endnote content
  def process_note_with_testimonia(parts, endnote_sources, source_type, note_content, prefix: nil)
    return if note_content.blank?

    # First, parse apparatus notes (lac, om, inc, rubric, em)
    apparatus_parsed = parse_apparatus_notes_from_note(note_content)

    # Add apparatus notes to appropriate series
    apparatus_parsed[:apparatus_notes].each do |note|
      case note[:type]
      when :lac
        # D-series: manuscript deficiencies
        # Format: "locus_text] lac. siglum"
        locus_escaped = escape_latex(note[:locus_text])
        siglum_formatted = format_siglum_with_mathfrak(note[:siglum])
        parts << "\\edtext{}{\\Dfootnote{#{locus_escaped}] lac. #{siglum_formatted}}}"
      when :om
        # D-series: manuscript deficiencies (entire verse/line omitted)
        # Format: "om. siglum"
        siglum_formatted = format_siglum_with_mathfrak(note[:siglum])
        parts << "\\edtext{}{\\Dfootnote{om. #{siglum_formatted}}}"
      when :om_verse_level
        # D-series: manuscript deficiencies (specific word omitted at locus)
        # Format: "lemma] om. siglum"
        lemma_escaped = escape_latex(note[:lemma])
        # Handle multiple sigla separated by spaces
        sigla_formatted = note[:siglum].split(/\s+/).map { |s| format_siglum_with_mathfrak(s) }.join(" ")
        parts << "\\edtext{}{\\Dfootnote{#{lemma_escaped}] om. #{sigla_formatted}}}"
      when :inc
        # E-series: paratextual notes
        # Format: "inc. content siglum"
        content_escaped = escape_latex(note[:content])
        siglum_formatted = format_siglum_with_mathfrak(note[:siglum])
        parts << "\\edtext{}{\\Efootnote{inc. #{content_escaped} #{siglum_formatted}}}"
      when :rubric
        # E-series: paratextual notes
        # Format: "rubric: content"
        content_escaped = escape_latex(note[:content])
        parts << "\\edtext{}{\\Efootnote{rubric: #{content_escaped}}}"
      when :em
        # C-series: critical apparatus (emendations)
        # Format: "lemma] em.; readings (comment)"
        # Example output: "piṇḍa] em.; pi।ṅda vulg. (daṇḍa susp., fort. ex err. OCR)"
        lemma_escaped = escape_latex(note[:lemma])
        readings_escaped = escape_latex(note[:readings])

        apparatus_content = "#{lemma_escaped}] em.; #{readings_escaped}"
        if note[:comment].present?
          comment_escaped = escape_latex(note[:comment])
          apparatus_content += " #{comment_escaped}"
        end

        parts << "\\edtext{}{\\Cfootnote{#{apparatus_content}}}"
      end
    end

    # Then, parse testimonia from remaining text
    parsed = parse_testimonia_from_note(apparatus_parsed[:remaining_text])

    # Add testimonia as A-series footnotes
    parsed[:testimonia].each do |t|
      lemma_escaped = escape_latex(t[:lemma])
      reference_escaped = sanitize_for_footnote(escape_latex(t[:reference]))
      parts << "\\edtext{}{\\Afootnote{#{lemma_escaped}] cf. #{reference_escaped}}}"
    end

    # Add remaining content as B-series endnote
    if parsed[:remaining_text].present?
      remaining_latex = sanitize_for_footnote(@markdown_converter.convert(parsed[:remaining_text], for_footnote: true))
      if remaining_latex.present?
        content = prefix.present? ? "#{prefix}: #{remaining_latex}" : remaining_latex
        add_endnote(parts, endnote_sources, source_type, content)
      end
    end
  end

  # Parse critical apparatus notes (lac, om, inc, rubric, em) from verse-level notes
  # These are standard philological apparatus note types:
  # - lac (lacuna): text missing/illegible in manuscript
  # - om (omit): text omitted in manuscript
  # - inc (incipit): opening formula/beginning of text
  # - rubric: manuscript rubrics/headings
  # - em (emendation): editorial emendation with apparatus entry
  #
  # @param note [String] The note content to parse
  # @return [Hash] { apparatus_notes: [{type:, ...}], remaining_text: String }
  def parse_apparatus_notes_from_note(note)
    return { apparatus_notes: [], remaining_text: note } if note.blank?

    apparatus_notes = []

    # Pattern for lac (lacuna) - multiple formats:
    # 1. "1.4d post †kiṃ vā śa…† (S999): lac." - single corrupt text with optional prefix
    # 2. "1.11a †ttvato†, c †rā devo†, d †śakti† (S999): lac." - multiple pada-specific corrupt texts
    # 3. "1.14c-1.15b (IM127): lac." - entire verse range missing in manuscript (lacuna spans 1.14c through 1.15b)
    #
    # Structure: <locus_info> (<siglum>): lac.
    # where locus_info can be:
    #   - verse.pada range indicating entire span is missing (e.g., 1.14c-1.15b)
    #   - verse.pada with optional corrupt text and comma-separated additional padas
    lac_pattern = /^([\d.]+[a-z]*(?:-[\d.]+[a-z]*)?(?:\s+(?:post\s+|ante\s+|ad\s+)?†[^†]+†)?(?:,\s*[a-z]+\s*†[^†]+†)*)\s*\(([^)]+)\):\s*lac\.?$/i

    # Pattern for om (omit) - multiple formats:
    # 1. Simple format: "om: C123" or "om.: S779 S999" (entire verse/line omitted)
    # 2. Verse-level format: "1.4a uvāca ] om. S999" (specific word omitted at locus)
    #
    # The verse-level format captures:
    # - locus (e.g., "1.4a")
    # - lemma (e.g., "uvāca") - the word that is omitted
    # - siglum(s) (e.g., "S999" or "S779 S999")
    om_pattern = /^om\.?:\s*(.+)$/i
    om_verse_level_pattern = /^([\d.]+[a-z]*(?:-[a-z])?)\s+([\p{L}\p{M}\s।\-°]+?)\s*\]\s*om\.?\s+(.+)$/i

    # Pattern for inc (incipit): "inc.: content (siglum)"
    inc_pattern = /^inc\.?:\s*(.+?)\s*\(([^)]+)\)$/i

    # Pattern for rubric: "rubric: content"
    rubric_pattern = /^rubric:\s*(.+)$/i

    # Pattern for em (emendation) - manual editorial corrections:
    # Format: "1.42a piṇḍa ] em.; pi।ṅda vulg. (daṇḍa susp., fort. ex err. OCR)"
    # Or simpler: "1.42a piṇḍa ] em.; pi।ṅda vulg."
    #
    # Structure: <locus> <lemma> ] em.; <readings_and_sigla> (optional comment)
    # - locus: verse.pada reference (e.g., 1.42a, 2.3cd)
    # - lemma: the adopted reading (Sanskrit text)
    # - ] em.; - standard emendation marker
    # - readings_and_sigla: variant readings with sigla (e.g., "pi।ṅda vulg.")
    # - optional comment in parentheses at the end
    #
    # The regex captures:
    # 1. locus (e.g., "1.42a")
    # 2. lemma (e.g., "piṇḍa")
    # 3. readings and sigla, potentially with trailing comment (e.g., "pi।ṅda vulg. (daṇḍa susp., fort. ex err. OCR)")
    em_pattern = /^([\d.]+[a-z]*(?:-[a-z])?)\s+([\p{L}\p{M}\s।\-°]+?)\s*\]\s*em\.?;\s*(.+)$/i

    # Split into paragraphs (double newlines) to preserve markdown table structure
    # Then process lines within each paragraph
    remaining_paragraphs = []

    note.split(/\n\n+/).each do |paragraph|
      paragraph = paragraph.strip
      next if paragraph.empty?

      # Process each line within the paragraph
      paragraph_remaining_lines = []
      paragraph.split(/\n/).each do |line|
        line = line.strip
        next if line.empty?

        # Try matching each pattern
        if (match = line.match(lac_pattern))
          apparatus_notes << {
            type: :lac,
            locus_text: match[1].strip,
            siglum: match[2].strip
          }
        elsif (match = line.match(om_verse_level_pattern))
          # Verse-level omission: "1.4a uvāca ] om. S999"
          apparatus_notes << {
            type: :om_verse_level,
            locus: match[1].strip,
            lemma: match[2].strip,
            siglum: match[3].strip
          }
        elsif (match = line.match(om_pattern))
          apparatus_notes << {
            type: :om,
            siglum: match[1].strip
          }
        elsif (match = line.match(inc_pattern))
          apparatus_notes << {
            type: :inc,
            content: match[1].strip,
            siglum: match[2].strip
          }
        elsif (match = line.match(rubric_pattern))
          apparatus_notes << {
            type: :rubric,
            content: match[1].strip
          }
        elsif (match = line.match(em_pattern))
          # Parse the readings/sigla portion, separating optional trailing comment
          readings_part = match[3].strip
          comment = nil

          # Check for trailing parenthetical comment (must be at end of line)
          # This handles cases like "pi।ṅda vulg. (daṇḍa susp., fort. ex err. OCR)"
          if readings_part.match?(/\([^)]+\)$/)
            readings_part, comment = readings_part.match(/^(.+?)\s*(\([^)]+\))$/).captures
            readings_part = readings_part.strip
            comment = comment.strip
          end

          apparatus_notes << {
            type: :em,
            locus: match[1].strip,
            lemma: match[2].strip,
            readings: readings_part,
            comment: comment
          }
        else
          paragraph_remaining_lines << line
        end
      end

      # Preserve the paragraph with single newlines between lines
      remaining_paragraphs << paragraph_remaining_lines.join("\n") if paragraph_remaining_lines.any?
    end

    {
      apparatus_notes: apparatus_notes,
      remaining_text: remaining_paragraphs.join("\n\n")
    }
  end
end
