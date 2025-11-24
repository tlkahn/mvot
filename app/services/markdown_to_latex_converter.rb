# Service to convert GitHub-Flavored Markdown to LaTeX
# Uses pandoc-ruby for conversion with post-processing for Sanskrit text needs
class MarkdownToLatexConverter
  attr_reader :logs

  def initialize(options = {})
    @options = default_options.merge(options)
    @logs = []
    @script = options[:script] || :iast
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

    # Trim whitespace
    latex.strip
  end

  # Prepare LaTeX text for use in reledmac footnotes
  # Replaces paragraph breaks with \par since \Xfootnote commands don't support paragraph breaks
  def prepare_for_footnote(latex)
    # Replace double newlines (paragraph breaks) with \par
    latex = latex.gsub(/\n\n+/, ' \\par ')

    # Remove any existing \par commands that pandoc might have added and normalize them
    latex = latex.gsub(/\\par\s*/, '\\par ')

    # Clean up extra spaces around \par
    latex = latex.gsub(/\s*\\par\s*/, ' \\par ')

    # Remove leading/trailing \par
    latex = latex.gsub(/^\s*\\par\s*/, "")
                 .gsub(/\s*\\par\s*$/, "")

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

  def log_info(message)
    @logs << { level: :info, message: message }
    Rails.logger.info(message)
  end

  def log_error(message)
    @logs << { level: :error, message: message }
    Rails.logger.error(message)
  end
end
