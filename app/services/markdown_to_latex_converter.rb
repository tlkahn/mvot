# Service to convert GitHub-Flavored Markdown to LaTeX
# Uses pandoc-ruby for conversion with post-processing for Sanskrit text needs
# Supports citation syntax: @cite_key, [@cite_key], @cite_key [p. 123]
class MarkdownToLatexConverter
  attr_reader :logs

  def initialize(options = {})
    @options = default_options.merge(options)
    @logs = []
    @script = options[:script] || :iast
    @bibliography = options[:bibliography]
    @base_path = options[:base_path]  # Base directory for resolving relative paths (e.g., images)
  end

  # Convert markdown text to LaTeX
  # @param markdown [String] The markdown text to convert
  # @param for_footnote [Boolean] Whether this is for a reledmac footnote (replaces paragraph breaks with \par)
  # @return [String] LaTeX formatted text
  def convert(markdown, for_footnote: false)
    return "" if markdown.blank?

    begin
      # Remove Obsidian links before conversion (they cause LaTeX compilation issues)
      markdown = remove_obsidian_links(markdown)

      # Extract raw LaTeX blocks before Pandoc processing (they'll be restored after)
      markdown, latex_blocks = extract_raw_latex_blocks(markdown)

      # Process latex:figure directives (replace code blocks with images)
      markdown = process_latex_figure_directives(markdown)

      # For footnotes, convert markdown tables to tabbing environment before pandoc
      # (longtable doesn't work in reledmac notes)
      markdown = preprocess_tables_for_footnote(markdown) if for_footnote

      # Process citations before pandoc conversion (to avoid pandoc escaping @)
      markdown = process_citations(markdown)

      # Process manuscript sigla before pandoc conversion
      markdown = process_manuscript_sigla(markdown)

      # Use pandoc to convert markdown to LaTeX
      converter = PandocRuby.new(markdown, from: :markdown, to: :latex)
      converter.convert(*@options[:pandoc_options])
      latex = converter.to_s

      # Post-process the LaTeX output
      latex = post_process(latex, for_footnote: for_footnote)

      # Restore raw LaTeX blocks
      latex = restore_raw_latex_blocks(latex, latex_blocks)

      log_info("Successfully converted markdown to LaTeX (#{markdown.length} chars -> #{latex.length} chars)")
      latex
    rescue StandardError => e
      log_error("Failed to convert markdown to LaTeX: #{e.message}")
      # Fallback to basic escaping if pandoc fails
      escape_latex(markdown)
    end
  end

  private

  # Remove Obsidian links from markdown text
  # Converts [text](obsidian://...) to just "text"
  # This prevents LaTeX compilation issues with special characters in URLs
  def remove_obsidian_links(markdown)
    # Match markdown links with obsidian:// protocol and replace with just the link text
    markdown.gsub(/\[([^\]]+)\]\(obsidian:\/\/[^)]+\)/, '\1')
  end

  # Extract raw LaTeX blocks from markdown before Pandoc processing
  # Syntax: <!-- latex:table --> ... <!-- /latex:table -->
  #     or: <!-- latex:raw --> ... <!-- /latex:raw -->
  # The content between these tags is passed through as-is to LaTeX output
  # @param markdown [String] The markdown text
  # @return [Array<String, Hash>] The modified markdown and a hash of placeholders to LaTeX content
  def extract_raw_latex_blocks(markdown)
    blocks = {}
    counter = 0

    # Match <!-- latex:table --> or <!-- latex:raw --> blocks
    processed = markdown.gsub(%r{<!--\s*latex:(table|raw)\s*-->\s*\n?(.*?)\n?<!--\s*/latex:\1\s*-->}m) do
      block_type = $1
      content = $2.strip
      # Use a placeholder without underscores to avoid Pandoc escaping them
      placeholder = "LATEXBLOCKPLACEHOLDER#{counter}XEND"
      counter += 1
      blocks[placeholder] = content
      log_info("Extracted raw LaTeX #{block_type} block (#{content.length} chars)")
      placeholder
    end

    [ processed, blocks ]
  end

  # Restore raw LaTeX blocks after Pandoc processing
  # @param latex [String] The LaTeX output from Pandoc
  # @param blocks [Hash] Hash mapping placeholders to raw LaTeX content
  # @return [String] LaTeX with raw blocks restored
  def restore_raw_latex_blocks(latex, blocks)
    blocks.each do |placeholder, content|
      # Use block form to avoid backreference interpretation of \& \1 etc in content
      latex = latex.gsub(placeholder) { content }
    end
    latex
  end

  # Process latex:figure directives to replace code blocks with images
  # Syntax: <!-- latex:figure path/to/image.png "Optional caption" -->
  # The directive must immediately precede a fenced code block (```)
  # The code block will be replaced with a LaTeX figure environment
  #
  # Example:
  #   <!-- latex:figure assets/diagram.png "Textual Lineage" -->
  #   ```
  #   ASCII diagram here...
  #   ```
  #
  # Becomes:
  #   \begin{figure}[htbp]
  #   \centering
  #   \includegraphics[width=\textwidth]{assets/diagram.png}
  #   \caption{Textual Lineage}
  #   \end{figure}
  def process_latex_figure_directives(markdown)
    # Pattern matches:
    # - HTML comment with latex:figure directive
    # - Optional caption in quotes
    # - Followed by a fenced code block (``` with optional language, content, closing ```)
    pattern = /
      <!--\s*latex:figure\s+    # Opening comment with directive
      ([^\s"]+)                 # Image path (no spaces or quotes)
      (?:\s+"([^"]*)")?         # Optional caption in quotes
      \s*-->\s*\n               # Closing comment and newline
      ```[^\n]*\n               # Opening fence with optional language
      .*?                       # Code block content (non-greedy)
      ```                       # Closing fence
    /mx

    markdown.gsub(pattern) do
      image_path = $1
      caption = $2

      # Resolve relative paths using base_path if provided
      resolved_path = resolve_image_path(image_path)

      # Build LaTeX figure environment
      latex = "\\begin{figure}[htbp]\n"
      latex += "\\centering\n"
      latex += "\\includegraphics[width=0.9\\textwidth]{#{resolved_path}}\n"
      latex += "\\caption{#{caption}}\n" if caption.present?
      latex += "\\end{figure}"

      latex
    end
  end

  # Resolve image path relative to base_path
  # Returns absolute path if base_path is set, otherwise returns the original path
  def resolve_image_path(image_path)
    return image_path if @base_path.blank?
    return image_path if Pathname.new(image_path).absolute?

    # Resolve relative to base_path
    resolved = Pathname.new(@base_path).join(image_path)

    # Return absolute path if file exists, otherwise return original
    if resolved.exist?
      resolved.to_s
    else
      log_warn("Image not found: #{resolved}")
      image_path
    end
  end

  # Resolve relative image paths in \includegraphics commands from Pandoc output
  # Converts relative paths to absolute paths based on base_path
  def resolve_includegraphics_paths(latex)
    return latex if @base_path.blank?

    # Match \includegraphics with optional arguments and capture the path
    # Pattern: \includegraphics[...]{path} or \includegraphics{path}
    latex.gsub(/\\includegraphics(\[[^\]]*\])?\{([^}]+)\}/) do |_match|
      options = $1 || ""
      image_path = $2

      resolved_path = resolve_image_path(image_path)
      "\\includegraphics#{options}{#{resolved_path}}"
    end
  end

  # Remove Pandoc's \def\LTcaptype{none} wrapper around longtables
  # Pandoc wraps captionless longtables like: {\def\LTcaptype{none} ... \end{longtable}}
  # This causes "No counter 'none' defined" errors in LaTeX
  def remove_ltcaptype_wrapper(latex)
    # Remove the opening wrapper: {\def\LTcaptype{none}...
    latex = latex.gsub(/\{\\def\\LTcaptype\{none\}[^\n]*\n/, "")

    # Remove the closing brace after \end{longtable}
    latex = latex.gsub(/(\\end\{longtable\})\s*\}/, '\1')

    latex
  end

  # Convert markdown tables to LaTeX tabbing environment for use in footnotes
  # This is done before pandoc to prevent longtable generation
  def preprocess_tables_for_footnote(markdown)
    markdown.gsub(/^(\|[^\n]+\|\n)+/m) do |table|
      convert_markdown_table_to_tabbing(table)
    end
  end

  # Convert a markdown pipe table to LaTeX tabbing environment
  def convert_markdown_table_to_tabbing(table)
    rows = table.strip.split("\n")
    # Skip separator row (contains only |, -, :, and spaces - multi-column tables have internal |)
    rows = rows.reject { |r| r.match?(/^[\|\s\-:]+$/) && r.include?("-") }

    return "" if rows.empty?

    # Parse cells from each row
    parsed_rows = rows.map do |row|
      row.split("|").map(&:strip).reject(&:empty?)
    end

    return "" if parsed_rows.empty?

    # Calculate column widths for alignment
    num_cols = parsed_rows.map(&:size).max
    col_widths = Array.new(num_cols, 0)
    parsed_rows.each do |cells|
      cells.each_with_index do |cell, i|
        col_widths[i] = [ col_widths[i], cell.length ].max
      end
    end

    # Build tabbing environment with calculated tab stops
    # Use \hspace based on max column width (approximate 0.6em per character)
    tab_stops = col_widths[0...-1].map { |w| "\\hspace{#{(w * 0.6).round(1)}em}\\=" }.join

    lines = parsed_rows.map do |cells|
      # Convert markdown formatting in each cell to LaTeX
      cells.map { |cell| convert_markdown_inline_formatting(cell) }.join(" \\> ")
    end

    "\\begin{tabbing}\n#{tab_stops}\\kill\n#{lines.join(" \\\\\n")}\n\\end{tabbing}"
  end

  # Convert markdown inline formatting (bold, italic) to LaTeX
  def convert_markdown_inline_formatting(text)
    return text if text.blank?

    # Convert **bold** to \textbf{bold} (must be before italic)
    text = text.gsub(/\*\*([^*]+)\*\*/, '\\textbf{\1}')

    # Convert *italic* to \emph{italic}
    text = text.gsub(/\*([^*]+)\*/, '\\emph{\1}')

    # Convert `code` to \texttt{code}
    text = text.gsub(/`([^`]+)`/, '\\texttt{\1}')

    text
  end

  def default_options
    {
      pandoc_options: [
        "--wrap=preserve",  # Preserve line wrapping
        "--no-highlight"    # Don't add syntax highlighting
      ]
    }
  end

  # Post-process pandoc output to clean it up
  def post_process(latex, for_footnote: false)
    # Remove document structure that pandoc adds
    latex = latex.gsub(/\\documentclass\{.*?\}/, "")
                 .gsub(/\\begin\{document\}/, "")
                 .gsub(/\\end\{document\}/, "")
                 .gsub(/\\usepackage\{.*?\}/, "")

    # Remove Pandoc's \def\LTcaptype{none} wrapper around longtables
    # This causes "No counter 'none' defined" errors
    latex = remove_ltcaptype_wrapper(latex)

    # Resolve relative image paths in \includegraphics commands
    latex = resolve_includegraphics_paths(latex)

    # Clean up excessive newlines
    latex = latex.gsub(/\n{3,}/, "\n\n")

    # For reledmac footnotes, replace paragraph breaks with \par
    latex = prepare_for_footnote(latex) if for_footnote

    # Wrap script-specific text in appropriate font commands
    # Always process to handle Sharada in editorial notes
    latex = wrap_script_text(latex)

    # Convert Unicode symbols to TeX macros (uses shared mapping from LatexExporter)
    latex = convert_unicode_to_tex(latex)

    # Trim whitespace
    latex.strip
  end

  # Prepare LaTeX text for use in reledmac footnotes
  # Replaces paragraph breaks with \par since \Xfootnote commands don't support paragraph breaks
  def prepare_for_footnote(latex)
    # Wrap list environments in \parbox to make them work in reledmac notes
    # Without this, itemize/enumerate cause "No counter 'none' defined" error
    latex = wrap_lists_in_parbox(latex)

    # Replace double newlines (paragraph breaks) with \par
    latex = latex.gsub(/\n\n+/, ' \\par ')

    # Remove any existing \par commands that pandoc might have added and normalize them
    # Use word boundary to avoid matching \parencite, \parencites, etc.
    latex = latex.gsub(/\\par(?![a-zA-Z])\s*/, '\\par ')

    # Clean up extra spaces around \par (again with word boundary)
    latex = latex.gsub(/\s*\\par(?![a-zA-Z])\s*/, ' \\par ')

    # Replace quote environment with quoting environment for better spacing control in footnotes
    # The quoting package allows configurable spacing (set to 0pt in preamble)
    latex = latex.gsub(/\\begin\{quote\}/, '\\begin{quoting}')
                 .gsub(/\\end\{quote\}/, '\\end{quoting}')

    # Remove \par before \begin{quoting} - the environment provides its own spacing
    latex = latex.gsub(/\s*\\par(?![a-zA-Z])\s*(\\begin\{quoting\})/, ' \1')

    # Remove \par after \end{quoting} - the environment provides its own spacing
    latex = latex.gsub(/(\\end\{quoting\})\s*\\par(?![a-zA-Z])\s*/, '\1 ')

    # Remove leading/trailing \par
    latex = latex.gsub(/^\s*\\par(?![a-zA-Z])\s*/, "")
                 .gsub(/\s*\\par(?![a-zA-Z])\s*$/, "")

    latex
  end

  # Convert complex environments to footnote-compatible formats
  # reledmac notes don't support itemize/enumerate/longtable due to counter issues
  def wrap_lists_in_parbox(latex)
    # Convert longtable to simple tabular (longtable doesn't work in notes)
    latex = convert_longtable_to_tabular(latex)

    # Convert itemize to eledmac-compatible format using \lmark for bullets
    latex = convert_itemize_for_footnote(latex)

    # Convert enumerate to simple numbered format
    latex = convert_enumerate_for_footnote(latex)

    latex
  end

  # Convert longtable/tabular environments to plain text format
  # Tables cannot be used inside reledmac notes - they cause compilation errors
  def convert_longtable_to_tabular(latex)
    # Remove the \def\LTcaptype{none} wrapper that pandoc adds
    latex = latex.gsub(/\{\\def\\LTcaptype\{none\}[^\n]*\n/m, "")

    # Convert longtable environments to plain text
    # First handle simple longtables
    latex = latex.gsub(/\\begin\{longtable\}[^\n]*\n(.*?)\\end\{longtable\}\s*\}?/m) do
      content = $1
      convert_table_to_text(content)
    end

    # Handle any tabular environments that might exist
    latex = latex.gsub(/\\begin\{tabular\}[^\n]*\n(.*?)\\end\{tabular\}/m) do
      content = $1
      convert_table_to_text(content)
    end

    latex
  end

  # Convert table content to plain text format
  def convert_table_to_text(content)
    # Remove table-specific commands
    content = content.gsub(/\\toprule\\noalign\{\}/, "")
    content = content.gsub(/\\midrule\\noalign\{\}/, "")
    content = content.gsub(/\\bottomrule\\noalign\{\}/, "")
    content = content.gsub(/\\hline/, "")
    content = content.gsub(/\\endhead/, "")
    content = content.gsub(/\\endlastfoot/, "")

    # Remove minipage wrappers
    content = content.gsub(/\\begin\{minipage\}\[[^\]]*\]\{[^}]*\}\\raggedright\s*/, "")
    content = content.gsub(/\\end\{minipage\}/, "")

    # Split into rows (separated by \\)
    rows = content.split(/\s*\\\\\s*/).map(&:strip).reject(&:empty?)

    # Process each row - columns are separated by &
    formatted_rows = rows.map do |row|
      cells = row.split(/\s*&\s*/).map(&:strip)
      # Join cells with a separator
      cells.join(" --- ")
    end

    # Join rows with line breaks
    formatted_rows.join(" / ")
  end

  # Convert itemize to a simple bullet format that works in footnotes
  def convert_itemize_for_footnote(latex)
    latex.gsub(/\\begin\{itemize\}\s*\\tightlist\s*(.*?)\\end\{itemize\}/m) do
      content = $1
      items = content.split(/\\item\s*/).reject(&:blank?)
      items.map { |item| "--- #{item.strip}" }.join(" \\\\ ")
    end.gsub(/\\begin\{itemize\}\s*(.*?)\\end\{itemize\}/m) do
      content = $1
      items = content.split(/\\item\s*/).reject(&:blank?)
      items.map { |item| "--- #{item.strip}" }.join(" \\\\ ")
    end
  end

  # Convert enumerate to simple numbered format
  def convert_enumerate_for_footnote(latex)
    latex.gsub(/\\begin\{enumerate\}\s*\\tightlist\s*(.*?)\\end\{enumerate\}/m) do
      content = $1
      items = content.split(/\\item\s*/).reject(&:blank?)
      items.each_with_index.map { |item, i| "(#{i + 1}) #{item.strip}" }.join(" \\\\ ")
    end.gsub(/\\begin\{enumerate\}\s*(.*?)\\end\{enumerate\}/m) do
      content = $1
      items = content.split(/\\item\s*/).reject(&:blank?)
      items.each_with_index.map { |item, i| "(#{i + 1}) #{item.strip}" }.join(" \\\\ ")
    end
  end

  # Wrap Devanagari or Sharada text in appropriate font commands
  def wrap_script_text(latex)
    # Always wrap Sharada text regardless of script option, since it appears in editorial notes
    # Wrap Sharada Unicode text (U+11180-U+111DF)
    latex = latex.gsub(/([\u{11180}-\u{111DF}]+)/) { "\\sharada{#{$1}}" }

    # Always wrap Devanagari text regardless of script option, since it appears in editorial notes
    # Wrap Devanagari Unicode text (U+0900-U+097F)
    latex = latex.gsub(/([\u0900-\u097F]+)/) { "{\\devanagarifont #{$1}}" }

    # Convert Greek letters to LaTeX math mode equivalents
    # This ensures they render correctly regardless of main font's Greek support
    latex = convert_greek_to_latex(latex)

    latex
  end

  # Convert Unicode Greek letters to LaTeX math mode
  # Handles both lowercase and uppercase Greek letters commonly used in stemmatology
  GREEK_TO_LATEX = {
    # Lowercase
    "α" => "$\\alpha$",
    "β" => "$\\beta$",
    "γ" => "$\\gamma$",
    "δ" => "$\\delta$",
    "ε" => "$\\epsilon$",
    "ζ" => "$\\zeta$",
    "η" => "$\\eta$",
    "θ" => "$\\theta$",
    "ι" => "$\\iota$",
    "κ" => "$\\kappa$",
    "λ" => "$\\lambda$",
    "μ" => "$\\mu$",
    "ν" => "$\\nu$",
    "ξ" => "$\\xi$",
    "ο" => "o",  # omicron - use regular o
    "π" => "$\\pi$",
    "ρ" => "$\\rho$",
    "σ" => "$\\sigma$",
    "ς" => "$\\varsigma$",
    "τ" => "$\\tau$",
    "υ" => "$\\upsilon$",
    "φ" => "$\\phi$",
    "χ" => "$\\chi$",
    "ψ" => "$\\psi$",
    "ω" => "$\\omega$",
    # Uppercase
    "Α" => "A",  # Alpha - use regular A
    "Β" => "B",  # Beta - use regular B
    "Γ" => "$\\Gamma$",
    "Δ" => "$\\Delta$",
    "Ε" => "E",  # Epsilon - use regular E
    "Ζ" => "Z",  # Zeta - use regular Z
    "Η" => "H",  # Eta - use regular H
    "Θ" => "$\\Theta$",
    "Ι" => "I",  # Iota - use regular I
    "Κ" => "K",  # Kappa - use regular K
    "Λ" => "$\\Lambda$",
    "Μ" => "M",  # Mu - use regular M
    "Ν" => "N",  # Nu - use regular N
    "Ξ" => "$\\Xi$",
    "Ο" => "O",  # Omicron - use regular O
    "Π" => "$\\Pi$",
    "Ρ" => "P",  # Rho - use regular P
    "Σ" => "$\\Sigma$",
    "Τ" => "T",  # Tau - use regular T
    "Υ" => "$\\Upsilon$",
    "Φ" => "$\\Phi$",
    "Χ" => "X",  # Chi - use regular X
    "Ψ" => "$\\Psi$",
    "Ω" => "$\\Omega$"
  }.freeze

  def convert_greek_to_latex(latex)
    return latex if latex.blank?

    GREEK_TO_LATEX.each do |greek, tex|
      latex = latex.gsub(greek, tex)
    end

    latex
  end

  # Convert Unicode symbols to TeX macros using shared mapping from LatexExporter
  def convert_unicode_to_tex(latex)
    return latex if latex.blank?

    latex.gsub(LatexExporter::UNICODE_TO_TEX_PATTERN) { |ch| LatexExporter::UNICODE_TO_TEX[ch] }
  end

  # Escape special LaTeX characters (fallback)
  def escape_latex(text)
    return "" if text.nil?

    text.to_s
        .gsub(/\\/, '\textbackslash{}')
        .gsub(/&/, '\\\&')
        .gsub(/%/, '\\\%')
        .gsub(/\$/, '\\\$')
        .gsub(/#/, '\\\#')
        .gsub(/_/, '\\\_')
        .gsub(/\{/, '\\\{')
        .gsub(/\}/, '\\\}')
        .gsub(/~/, '\textasciitilde{}')
        .gsub(/\^/, '\textasciicircum{}')
  end

  # Process manuscript siglum syntax and convert to LaTeX \mathfrak formatting
  # Syntax: {ms:SIGLUM}
  # Examples:
  #   {ms:S1409}    -> $\mathfrak{S}_{1409}$
  #   {ms:G}        -> $\mathfrak{G}$
  #   {ms:IM127}    -> $\mathfrak{IM}_{127}$
  #   {ms:N_A276_14} -> $\mathfrak{N}_{\mathrm{A276\_14}}$
  # @param text [String] The markdown text with manuscript sigla
  # @return [String] Text with sigla converted to LaTeX mathfrak commands
  def process_manuscript_sigla(text)
    return text if text.blank?

    # Match {ms:SIGLUM} patterns
    # Siglum can contain letters, numbers, and underscores
    text.gsub(/\{ms:([A-Za-z0-9_]+)\}/) do |_match|
      siglum = $1
      format_siglum_with_mathfrak(siglum)
    end
  end

  # Format siglum with \mathfrak{} for the leading letter group
  # The first letter group goes in \mathfrak{}, everything after goes in subscript
  # Entire expression is wrapped in $...$ for proper math mode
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

  # Process citation syntax and convert to LaTeX \cite commands
  # Supports:
  #   @cite_key           -> \cite{cite_key}
  #   [@cite_key]         -> \parencite{cite_key}
  #   @cite_key [p. 123]  -> \cite[p. 123]{cite_key}
  #   [@cite_key, p. 123] -> \parencite[p. 123]{cite_key}
  #   [@key1; @key2]      -> \parencites{key1}{key2}
  # @param text [String] The markdown text with citations
  # @return [String] Text with citations converted to LaTeX commands
  def process_citations(text)
    return text if text.blank?

    # Process bracketed citations first: [@key] or [@key, p. 123] or [@key1; @key2]
    text = process_bracketed_citations(text)

    # Process inline citations: @key or @key [p. 123]
    text = process_inline_citations(text)

    text
  end

  # Process bracketed citations: [@key], [@key, p. 123], [@key1; @key2]
  def process_bracketed_citations(text)
    # Match [@...] patterns
    text.gsub(/\[(@[^\]]+)\]/) do |_match|
      content = $1

      # Check for multiple citations separated by semicolons
      if content.include?(";")
        # Multiple citations: [@key1; @key2] -> \parencites{key1}{key2}
        keys = content.split(/\s*;\s*/).map { |c| c.strip.sub(/^@/, "") }
        # Filter out any empty keys
        keys = keys.reject(&:blank?)
        if keys.size > 1
          "\\parencites" + keys.map { |k| "{#{k}}" }.join
        elsif keys.size == 1
          "\\parencite{#{keys.first}}"
        else
          "[#{content}]" # Return original if no valid keys
        end
      else
        # Single citation, possibly with locator: [@key, p. 123]
        if content =~ /^@([\w:\-\.\/]+)(?:,\s*(.+))?$/
          cite_key = $1
          locator = $2&.strip

          if @bibliography && !@bibliography.key_exists?(cite_key)
            log_warn("Citation key not found in bibliography: #{cite_key}")
          end

          if locator.present?
            "\\parencite[#{locator}]{#{cite_key}}"
          else
            "\\parencite{#{cite_key}}"
          end
        else
          "[#{content}]" # Return original if pattern doesn't match
        end
      end
    end
  end

  # Process inline citations: @key or @key [p. 123]
  def process_inline_citations(text)
    # Match @cite_key optionally followed by [locator]
    # Citation keys can contain: letters, numbers, underscores, hyphens, colons, periods, slashes
    # But avoid matching email addresses (word@domain)
    # Key must end with alphanumeric (not punctuation) to avoid capturing sentence-ending periods
    text.gsub(/(?<![:\w])@([\w:\-\.\/]*[\w])(?:\s*\[([^\]]+)\])?/) do |_match|
      cite_key = $1
      locator = $2&.strip

      # Skip if this looks like it might be an email or other @ usage
      # (preceded by alphanumeric character - already handled by negative lookbehind)

      if @bibliography && !@bibliography.key_exists?(cite_key)
        log_warn("Citation key not found in bibliography: #{cite_key}")
      end

      if locator.present?
        "\\cite[#{locator}]{#{cite_key}}"
      else
        "\\cite{#{cite_key}}"
      end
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
end
