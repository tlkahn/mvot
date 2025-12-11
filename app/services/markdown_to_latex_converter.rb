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

      # Process citations before pandoc conversion (to avoid pandoc escaping @)
      markdown = process_citations(markdown)

      # Use pandoc to convert markdown to LaTeX
      converter = PandocRuby.new(markdown, from: :markdown, to: :latex)
      converter.convert(*@options[:pandoc_options])
      latex = converter.to_s

      # Post-process the LaTeX output
      latex = post_process(latex, for_footnote: for_footnote)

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

  # Wrap Devanagari or Sharada text in appropriate font commands
  def wrap_script_text(latex)
    # Always wrap Sharada text regardless of script option, since it appears in editorial notes
    # Wrap Sharada Unicode text (U+11180-U+111DF)
    latex = latex.gsub(/([\u{11180}-\u{111DF}]+)/) { "\\sharada{#{$1}}" }

    # Always wrap Devanagari text regardless of script option, since it appears in editorial notes
    # Wrap Devanagari Unicode text (U+0900-U+097F)
    latex = latex.gsub(/([\u0900-\u097F]+)/) { "{\\devanagarifont #{$1}}" }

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
