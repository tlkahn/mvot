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
  # @return [String] LaTeX formatted text
  def convert(markdown)
    return "" if markdown.blank?

    begin
      # Use pandoc to convert markdown to LaTeX
      converter = PandocRuby.new(markdown, from: :markdown, to: :latex)
      converter.convert(*@options[:pandoc_options])
      latex = converter.to_s

      # Post-process the LaTeX output
      latex = post_process(latex)

      log_info("Successfully converted markdown to LaTeX (#{markdown.length} chars -> #{latex.length} chars)")
      latex
    rescue StandardError => e
      log_error("Failed to convert markdown to LaTeX: #{e.message}")
      # Fallback to basic escaping if pandoc fails
      escape_latex(markdown)
    end
  end

  private

  def default_options
    {
      pandoc_options: [
        "--wrap=preserve",  # Preserve line wrapping
        "--no-highlight"    # Don't add syntax highlighting
      ]
    }
  end

  # Post-process pandoc output to clean it up
  def post_process(latex)
    # Remove document structure that pandoc adds
    latex = latex.gsub(/\\documentclass\{.*?\}/, "")
                 .gsub(/\\begin\{document\}/, "")
                 .gsub(/\\end\{document\}/, "")
                 .gsub(/\\usepackage\{.*?\}/, "")

    # Clean up excessive newlines
    latex = latex.gsub(/\n{3,}/, "\n\n")

    # Fix hyperlinks - pandoc may have mangled special characters in URLs
    # Convert \href{url}{text} to properly escaped version
    latex = fix_hyperlinks(latex)

    # Wrap script-specific text in appropriate font commands
    # Always process to handle Sharada in editorial notes
    latex = wrap_script_text(latex)

    # Trim whitespace
    latex.strip
  end

  # Fix hyperlinks to properly escape special characters in URLs
  # Pandoc may escape characters that break LaTeX, but we need to ensure
  # URLs with %, &, #, etc. are properly handled in \href{} commands
  def fix_hyperlinks(latex)
    # Match \href{url}{text} patterns
    latex.gsub(/\\href\{([^}]+)\}\{([^}]+)\}/) do
      url = $1
      text = $2

      # Unescape LaTeX escapes that pandoc may have added to URLs
      # URLs inside \href{} should not have LaTeX escaping
      url = url.gsub("\\_", "_")
               .gsub("\\%", "%")
               .gsub("\\#", "#")
               .gsub("\\&", "&")
               .gsub("\\{", "{")
               .gsub("\\}", "}")

      # Return properly formatted href
      "\\href{#{url}}{#{text}}"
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

    latex
  end

  # Escape special LaTeX characters (fallback)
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

  def log_info(message)
    @logs << { level: :info, message: message }
    Rails.logger.info(message)
  end

  def log_error(message)
    @logs << { level: :error, message: message }
    Rails.logger.error(message)
  end
end
