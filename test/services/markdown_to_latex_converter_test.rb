require "test_helper"

class MarkdownToLatexConverterTest < ActiveSupport::TestCase
  setup do
    @converter = MarkdownToLatexConverter.new
  end

  test "converts basic markdown to LaTeX" do
    markdown = "This is **bold** and *italic* text."
    latex = @converter.convert(markdown)

    assert_includes latex, "\\textbf{bold}"
    assert_includes latex, "\\emph{italic}"
  end

  test "returns empty string for blank markdown" do
    assert_equal "", @converter.convert("")
    assert_equal "", @converter.convert(nil)
    assert_equal "", @converter.convert("   ")
  end

  test "removes document structure from pandoc output" do
    markdown = "Simple text"
    latex = @converter.convert(markdown)

    refute_includes latex, "\\documentclass"
    refute_includes latex, "\\begin{document}"
    refute_includes latex, "\\end{document}"
    refute_includes latex, "\\usepackage"
  end

  test "removes Obsidian links" do
    markdown = "See [Link Text](obsidian://vault/file) for more."
    latex = @converter.convert(markdown)

    assert_includes latex, "Link Text"
    refute_includes latex, "obsidian://"
    refute_includes latex, "\\href"
  end

  test "removes multiple Obsidian links" do
    markdown = "[Link1](obsidian://vault1/file1) and [Link2](obsidian://vault2/file2)"
    latex = @converter.convert(markdown)

    assert_includes latex, "Link1"
    assert_includes latex, "Link2"
    refute_includes latex, "obsidian://"
  end

  test "preserves regular markdown links" do
    markdown = "See [Google](https://google.com) for search."
    latex = @converter.convert(markdown)

    assert_includes latex, "\\href{https://google.com}"
    assert_includes latex, "Google"
  end

  test "wraps Devanagari text in font commands" do
    markdown = "Sanskrit: श्रीदेवी"
    latex = @converter.convert(markdown)

    assert_includes latex, "{\\devanagarifont श्रीदेवी}"
  end

  test "wraps Sharada text in font commands" do
    # Sharada character U+11191 (𑆑)
    markdown = "Sharada: 𑆑𑆟"
    latex = @converter.convert(markdown)

    assert_includes latex, "\\sharada{𑆑𑆟}"
  end

  test "wraps multiple Devanagari segments" do
    markdown = "First देव then गण"
    latex = @converter.convert(markdown)

    assert_includes latex, "{\\devanagarifont देव}"
    assert_includes latex, "{\\devanagarifont गण}"
  end

  test "cleans up excessive newlines" do
    markdown = "Line 1\n\n\n\nLine 2"
    latex = @converter.convert(markdown)

    # Should reduce to maximum double newlines
    refute_match(/\n{3,}/, latex)
  end

  test "handles markdown with lists" do
    markdown = <<~MARKDOWN
      - Item 1
      - Item 2
      - Item 3
    MARKDOWN

    latex = @converter.convert(markdown)

    assert_includes latex, "\\begin{itemize}"
    assert_includes latex, "\\item"
    assert_includes latex, "\\end{itemize}"
  end

  test "handles markdown with code blocks" do
    markdown = <<~MARKDOWN
      Some code:

      ```
      def hello
        puts "world"
      end
      ```
    MARKDOWN

    latex = @converter.convert(markdown)

    # Pandoc converts code blocks to verbatim
    assert_includes latex, "\\begin{verbatim}"
    assert_includes latex, "\\end{verbatim}"
  end

  # Tests for footnote mode (paragraph handling)

  test "converts paragraph breaks to \\par when for_footnote is true" do
    markdown = "First paragraph.\n\nSecond paragraph."
    latex = @converter.convert(markdown, for_footnote: true)

    assert_includes latex, "\\par"
    assert_includes latex, "First paragraph"
    assert_includes latex, "Second paragraph"
  end

  test "does not convert paragraph breaks to \\par when for_footnote is false" do
    markdown = "First paragraph.\n\nSecond paragraph."
    latex = @converter.convert(markdown, for_footnote: false)

    # Should still have newlines, not \par
    assert_includes latex, "\n"
    refute_includes latex, "\\par"
  end

  test "converts multiple paragraph breaks to single \\par" do
    markdown = "Para 1.\n\n\n\nPara 2."
    latex = @converter.convert(markdown, for_footnote: true)

    # Should only have one \par between paragraphs
    assert_match(/Para 1.*\\par.*Para 2/m, latex)
    # Should not have multiple \par in a row
    refute_match(/\\par\s+\\par/, latex)
  end

  test "removes leading \\par in footnote mode" do
    markdown = "\n\nText starting with newlines."
    latex = @converter.convert(markdown, for_footnote: true)

    refute_match(/^\s*\\par/, latex)
    assert_includes latex, "Text starting with newlines"
  end

  test "removes trailing \\par in footnote mode" do
    markdown = "Text ending with newlines.\n\n"
    latex = @converter.convert(markdown, for_footnote: true)

    refute_match(/\\par\s*$/, latex)
    assert_includes latex, "Text ending with newlines"
  end

  test "handles complex markdown with paragraphs in footnote mode" do
    markdown = <<~MARKDOWN
      This is the first paragraph with **bold** text.

      This is the second paragraph with *italic* text.

      And a third paragraph.
    MARKDOWN

    latex = @converter.convert(markdown, for_footnote: true)

    # Should have \par between paragraphs
    assert_includes latex, "\\par"

    # Should still have formatting
    assert_includes latex, "\\textbf{bold}"
    assert_includes latex, "\\emph{italic}"

    # Should not have leading/trailing \par
    refute_match(/^\s*\\par/, latex)
    refute_match(/\\par\s*$/, latex)
  end

  test "normalizes existing \\par commands in footnote mode" do
    # Simulate markdown that might result in \par from pandoc
    markdown = "Text with paragraph.\n\nAnother paragraph."
    latex = @converter.convert(markdown, for_footnote: true)

    # Should have properly spaced \par
    assert_match(/\s\\par\s/, latex)
    # Should not have inconsistent spacing
    refute_match(/\\par{2,}/, latex)
  end

  test "handles Devanagari in footnote mode with paragraphs" do
    markdown = "Sanskrit word: देवी\n\nSecond paragraph with गणेश"
    latex = @converter.convert(markdown, for_footnote: true)

    # Should wrap Devanagari
    assert_includes latex, "{\\devanagarifont देवी}"
    assert_includes latex, "{\\devanagarifont गणेश}"

    # Should have \par between paragraphs
    assert_includes latex, "\\par"
  end

  test "handles Sharada in footnote mode with paragraphs" do
    markdown = "First: 𑆑𑆟\n\nSecond: 𑆤𑆳"
    latex = @converter.convert(markdown, for_footnote: true)

    # Should wrap Sharada
    assert_includes latex, "\\sharada{"

    # Should have \par between paragraphs
    assert_includes latex, "\\par"
  end

  test "handles lists in footnote mode" do
    markdown = <<~MARKDOWN
      Introduction paragraph.

      - Item 1
      - Item 2

      Conclusion paragraph.
    MARKDOWN

    latex = @converter.convert(markdown, for_footnote: true)

    # Should have list structure
    assert_includes latex, "\\begin{itemize}"
    assert_includes latex, "\\end{itemize}"

    # Should have \par separating sections
    assert_includes latex, "\\par"
  end

  test "handles single paragraph in footnote mode" do
    markdown = "Just a single paragraph with no breaks."
    latex = @converter.convert(markdown, for_footnote: true)

    # Should not have \par for single paragraph
    refute_includes latex, "\\par"
    assert_includes latex, "single paragraph"
  end

  test "handles mixed content in footnote mode" do
    markdown = <<~MARKDOWN
      This is a note about the word श्री.

      It appears in [Link](https://example.com) and see also 𑆑𑆟.

      Final thoughts with **emphasis**.
    MARKDOWN

    latex = @converter.convert(markdown, for_footnote: true)

    # Should wrap scripts
    assert_includes latex, "{\\devanagarifont श्री}"
    assert_includes latex, "\\sharada{"

    # Should have links
    assert_includes latex, "\\href"

    # Should have formatting
    assert_includes latex, "\\textbf{emphasis}"

    # Should have \par between paragraphs
    assert_includes latex, "\\par"

    # Count \par occurrences - should have 2 for 3 paragraphs
    par_count = latex.scan(/\\par/).length
    assert_equal 2, par_count
  end

  test "logs successful conversion" do
    markdown = "Test text"
    @converter.convert(markdown)

    # Check that logs were created
    assert @converter.logs.any? { |log| log[:level] == :info }
    assert @converter.logs.any? { |log| log[:message].include?("Successfully converted") }
  end

  test "escapes special LaTeX characters when pandoc unavailable" do
    # Test the escape_latex fallback method directly
    converter = MarkdownToLatexConverter.new
    result = converter.send(:escape_latex, "& % $ # _ { } ~ ^")

    # Should escape special characters
    assert_equal "\\& \\% \\$ \\# \\_ \\{ \\} \\textasciitilde{} \\textasciicircum{}", result
  end
end
