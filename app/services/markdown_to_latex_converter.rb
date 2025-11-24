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
      # Remove Obsidian links before conversion (they cause LaTeX compilation issues)
      markdown = remove_obsidian_links(markdown)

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
  def post_process(latex)
    # Remove document structure that pandoc adds
    latex = latex.gsub(/\\documentclass\{.*?\}/, "")
                 .gsub(/\\begin\{document\}/, "")
                 .gsub(/\\end\{document\}/, "")
                 .gsub(/\\usepackage\{.*?\}/, "")

    # Clean up excessive newlines
    latex = latex.gsub(/\n{3,}/, "\n\n")

    # Wrap script-specific text in appropriate font commands
    # Always process to handle Sharada in editorial notes
    latex = wrap_script_text(latex)

    # Trim whitespace
    latex.strip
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
