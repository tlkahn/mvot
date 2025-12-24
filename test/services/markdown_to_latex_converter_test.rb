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

    # Lists are converted to --- format for reledmac compatibility
    assert_includes latex, "--- Item 1"
    assert_includes latex, "--- Item 2"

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

  test "handles tables in footnote mode with tabbing environment" do
    markdown = <<~MARKDOWN
      | Header1 | Header2 |
      |---------|---------|
      | Cell1   | Cell2   |
      | Cell3   | Cell4   |
    MARKDOWN

    latex = @converter.convert(markdown, for_footnote: true)

    # Tables are converted to tabbing environment for reledmac compatibility
    assert_includes latex, "\\begin{tabbing}"
    assert_includes latex, "\\end{tabbing}"
    assert_includes latex, "Header1"
    assert_includes latex, "Cell1"

    # Should NOT have longtable (which doesn't work in reledmac notes)
    refute_includes latex, "\\begin{longtable}"
  end

  test "handles markdown formatting in table cells" do
    markdown = <<~MARKDOWN
      | Term | Definition |
      |------|------------|
      | *italic* | **bold** text |
      | `code` | normal |
    MARKDOWN

    latex = @converter.convert(markdown, for_footnote: true)

    # Markdown formatting should be converted to LaTeX
    assert_includes latex, "\\emph{italic}"
    assert_includes latex, "\\textbf{bold}"
    assert_includes latex, "\\texttt{code}"

    # Raw markdown markers should NOT be present
    refute_match(/\*italic\*/, latex)
    refute_match(/\*\*bold\*\*/, latex)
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

  # Citation processing tests

  test "converts inline citation @cite_key to \\cite{cite_key}" do
    markdown = "See @smith2020 for details."
    latex = @converter.convert(markdown)

    assert_includes latex, "\\cite{smith2020}"
    refute_includes latex, "@smith2020"
  end

  test "converts bracketed citation [@cite_key] to \\parencite{cite_key}" do
    markdown = "This is documented [@jones2019]."
    latex = @converter.convert(markdown)

    assert_includes latex, "\\parencite{jones2019}"
    refute_includes latex, "[@jones2019]"
  end

  test "converts inline citation with locator @key [p. 123] to \\cite[p. 123]{key}" do
    markdown = "As shown in @smith2020 [p. 45]."
    latex = @converter.convert(markdown)

    assert_includes latex, "\\cite[p. 45]{smith2020}"
  end

  test "converts bracketed citation with locator [@key, pp. 10-20] to \\parencite[pp. 10-20]{key}" do
    markdown = "Evidence suggests [@taylor2018, pp. 200-250]."
    latex = @converter.convert(markdown)

    assert_includes latex, "\\parencite[pp. 200-250]{taylor2018}"
  end

  test "converts multiple citations [@key1; @key2] to \\parencites{key1}{key2}" do
    markdown = "Multiple sources support this [@smith2020; @jones2019]."
    latex = @converter.convert(markdown)

    assert_includes latex, "\\parencites{smith2020}{jones2019}"
  end

  test "converts multiple inline citations" do
    markdown = "See @smith2020 and @jones2019 for details."
    latex = @converter.convert(markdown)

    assert_includes latex, "\\cite{smith2020}"
    assert_includes latex, "\\cite{jones2019}"
  end

  test "handles citation keys with hyphens and underscores" do
    markdown = "See @smith-jones_2020 for more."
    latex = @converter.convert(markdown)

    assert_includes latex, "\\cite{smith-jones_2020}"
  end

  test "handles citation keys with colons" do
    markdown = "Reference @doi:10.1000/example for data."
    latex = @converter.convert(markdown)

    assert_includes latex, "\\cite{doi:10.1000/example}"
  end

  test "does not convert email addresses as citations" do
    markdown = "Contact author@example.com for questions."
    latex = @converter.convert(markdown)

    # Should not treat email as citation
    refute_includes latex, "\\cite{example.com}"
    # Email should be preserved (possibly converted by pandoc)
    assert_includes latex, "author"
  end

  test "handles citations at start of text" do
    markdown = "@smith2020 argues that this is true."
    latex = @converter.convert(markdown)

    assert_includes latex, "\\cite{smith2020}"
  end

  test "handles citations at end of text" do
    markdown = "This is well-documented @smith2020"
    latex = @converter.convert(markdown)

    assert_includes latex, "\\cite{smith2020}"
  end

  test "handles citations in footnote mode" do
    markdown = "First paragraph with @smith2020.\n\nSecond paragraph."
    latex = @converter.convert(markdown, for_footnote: true)

    assert_includes latex, "\\cite{smith2020}"
    assert_includes latex, "\\par"
  end

  test "handles citations with Devanagari text" do
    markdown = "The word देवी is discussed in @smith2020."
    latex = @converter.convert(markdown)

    assert_includes latex, "\\cite{smith2020}"
    assert_includes latex, "{\\devanagarifont देवी}"
  end

  test "warns when citation key not found in bibliography" do
    bib_content = <<~BIBTEX
      @book{existing_key,
        author = {Author},
        title = {Title},
        year = {2020}
      }
    BIBTEX

    temp_file = Tempfile.new([ "test_bib", ".bib" ])
    temp_file.write(bib_content)
    temp_file.close

    bibliography = BibliographyParser.new([ temp_file.path ])
    converter = MarkdownToLatexConverter.new(bibliography: bibliography)

    markdown = "See @nonexistent_key for details."
    converter.convert(markdown)

    assert converter.logs.any? { |log| log[:level] == :warn && log[:message].include?("nonexistent_key") }

    temp_file.unlink
  end

  test "does not warn when citation key exists in bibliography" do
    bib_content = <<~BIBTEX
      @book{smith2020,
        author = {Smith},
        title = {Title},
        year = {2020}
      }
    BIBTEX

    temp_file = Tempfile.new([ "test_bib", ".bib" ])
    temp_file.write(bib_content)
    temp_file.close

    bibliography = BibliographyParser.new([ temp_file.path ])
    converter = MarkdownToLatexConverter.new(bibliography: bibliography)

    markdown = "See @smith2020 for details."
    converter.convert(markdown)

    refute converter.logs.any? { |log| log[:level] == :warn && log[:message].include?("smith2020") }

    temp_file.unlink
  end

  test "handles mixed citation styles in same text" do
    markdown = "See @smith2020 and [@jones2019, p. 100] for [@taylor2018; @brown2021]."
    latex = @converter.convert(markdown)

    assert_includes latex, "\\cite{smith2020}"
    assert_includes latex, "\\parencite[p. 100]{jones2019}"
    assert_includes latex, "\\parencites{taylor2018}{brown2021}"
  end

  # Blockquote tests

  test "converts blockquote to quote environment" do
    markdown = <<~MD
      Some text.

      > This is a quoted line.

      More text.
    MD

    latex = @converter.convert(markdown)

    assert_includes latex, "\\begin{quote}"
    assert_includes latex, "\\end{quote}"
    assert_includes latex, "This is a quoted line"
  end

  test "does not add extra \\par around blockquotes in footnote mode" do
    markdown = <<~MD
      Some text.

      > This is a quoted line.

      More text.
    MD

    latex = @converter.convert(markdown, for_footnote: true)

    # Should use quoting environment (not quote) in footnote mode for better spacing control
    assert_includes latex, "\\begin{quoting}"
    assert_includes latex, "\\end{quoting}"

    # Should NOT have \par immediately before \begin{quoting}
    refute_match(/\\par\s*\\begin\{quoting\}/, latex)

    # Should NOT have \par immediately after \end{quoting}
    refute_match(/\\end\{quoting\}\s*\\par/, latex)
  end

  test "handles blockquote with multiple paragraphs in footnote mode" do
    markdown = <<~MD
      Before.

      > First quoted paragraph.
      >
      > Second quoted paragraph.

      After.
    MD

    latex = @converter.convert(markdown, for_footnote: true)

    # Should use quoting environment in footnote mode
    assert_includes latex, "\\begin{quoting}"
    assert_includes latex, "\\end{quoting}"

    # Paragraphs inside the quote can have \par
    assert_includes latex, "First quoted paragraph"
    assert_includes latex, "Second quoted paragraph"

    # But not around the quoting environment itself
    refute_match(/\\par\s*\\begin\{quoting\}/, latex)
    refute_match(/\\end\{quoting\}\s*\\par/, latex)
  end

  test "handles multiple blockquotes in footnote mode" do
    markdown = <<~MD
      Before.

      > First quote.

      Middle text.

      > Second quote.

      After.
    MD

    latex = @converter.convert(markdown, for_footnote: true)

    # Should have two quoting environments
    assert_equal 2, latex.scan(/\\begin\{quoting\}/).length
    assert_equal 2, latex.scan(/\\end\{quoting\}/).length

    # Should have \par between middle text and surrounding content
    # but not adjacent to quoting environments
    refute_match(/\\par\s*\\begin\{quoting\}/, latex)
    refute_match(/\\end\{quoting\}\s*\\par/, latex)
  end

  # === latex:figure directive tests ===

  test "replaces code block with figure when latex:figure directive is present" do
    markdown = <<~MARKDOWN
      Some text before.

      <!-- latex:figure assets/diagram.png "Textual Lineage" -->
      ```
      ASCII diagram here
      ```

      Some text after.
    MARKDOWN

    latex = @converter.convert(markdown)

    assert_includes latex, "\\begin{figure}[htbp]"
    assert_includes latex, "\\centering"
    assert_includes latex, "\\includegraphics[width=0.9\\textwidth]{assets/diagram.png}"
    assert_includes latex, "\\caption{Textual Lineage}"
    assert_includes latex, "\\end{figure}"
    refute_includes latex, "ASCII diagram here"
  end

  test "latex:figure directive works without caption" do
    markdown = <<~MARKDOWN
      <!-- latex:figure path/to/image.png -->
      ```
      diagram content
      ```
    MARKDOWN

    latex = @converter.convert(markdown)

    assert_includes latex, "\\begin{figure}[htbp]"
    assert_includes latex, "\\includegraphics[width=0.9\\textwidth]{path/to/image.png}"
    refute_includes latex, "\\caption"
    refute_includes latex, "diagram content"
  end

  test "latex:figure directive preserves other code blocks" do
    markdown = <<~MARKDOWN
      <!-- latex:figure diagram.png -->
      ```
      replaced diagram
      ```

      Regular code block:

      ```ruby
      def hello
        puts "Hello"
      end
      ```
    MARKDOWN

    latex = @converter.convert(markdown)

    assert_includes latex, "\\begin{figure}[htbp]"
    refute_includes latex, "replaced diagram"
    # The regular code block should still be present (as verbatim or similar)
    assert_includes latex, "hello"
  end

  test "converts Greek letters to LaTeX math mode" do
    markdown = "The **α** branch and **β** witness show **γ** transmission."
    latex = @converter.convert(markdown)

    assert_includes latex, "$\\alpha$"
    assert_includes latex, "$\\beta$"
    assert_includes latex, "$\\gamma$"
  end

  # === Manuscript siglum tests ===
  # Note: Pandoc converts $...$ to \(...\) format, so we check for either format

  test "converts {ms:SIGLUM} to mathfrak formatted LaTeX" do
    markdown = "The reading in {ms:S1409} differs from {ms:B28}."
    latex = @converter.convert(markdown)

    # S1409 should become \mathfrak{S}_{1409} (pandoc wraps in \( \) instead of $ $)
    assert_includes latex, "\\mathfrak{S}_{1409}"
    # B28 should become \mathfrak{B}_{28}
    assert_includes latex, "\\mathfrak{B}_{28}"
    refute_includes latex, "{ms:S1409}"
    refute_includes latex, "{ms:B28}"
  end

  test "converts manuscript siglum with letters only" do
    markdown = "Manuscript {ms:G} is the oldest witness."
    latex = @converter.convert(markdown)

    # G should become \mathfrak{G}
    assert_includes latex, "\\mathfrak{G}"
    refute_includes latex, "{ms:G}"
  end

  test "converts manuscript siglum with underscore notation" do
    markdown = "See {ms:N_A276_14} for this reading."
    latex = @converter.convert(markdown)

    # N_A276_14 should become \mathfrak{N}_{\mathrm{A276\_14}}
    assert_includes latex, "\\mathfrak{N}_{\\mathrm{A276\\_14}}"
    refute_includes latex, "{ms:N_A276_14}"
  end

  test "converts manuscript siglum with multi-letter prefix" do
    markdown = "The {ms:IM127} manuscript shows lacunae."
    latex = @converter.convert(markdown)

    # IM127 should become \mathfrak{IM}_{127}
    assert_includes latex, "\\mathfrak{IM}_{127}"
    refute_includes latex, "{ms:IM127}"
  end

  test "handles multiple manuscript sigla in same text" do
    markdown = "Comparing {ms:S617}, {ms:S779}, and {ms:S999} reveals patterns."
    latex = @converter.convert(markdown)

    assert_includes latex, "\\mathfrak{S}_{617}"
    assert_includes latex, "\\mathfrak{S}_{779}"
    assert_includes latex, "\\mathfrak{S}_{999}"
  end

  test "handles manuscript sigla in bold text" do
    markdown = "The primary witness **{ms:C4245}** is important."
    latex = @converter.convert(markdown)

    assert_includes latex, "\\mathfrak{C}_{4245}"
  end

  test "handles manuscript sigla in footnote mode" do
    markdown = "First paragraph with {ms:B}.\n\nSecond paragraph with {ms:C}."
    latex = @converter.convert(markdown, for_footnote: true)

    assert_includes latex, "\\mathfrak{B}"
    assert_includes latex, "\\mathfrak{C}"
    assert_includes latex, "\\par"
  end

  test "handles manuscript sigla with Devanagari text" do
    markdown = "The word देवी in {ms:S1328} differs from {ms:S2145}."
    latex = @converter.convert(markdown)

    assert_includes latex, "{\\devanagarifont देवी}"
    assert_includes latex, "\\mathfrak{S}_{1328}"
    assert_includes latex, "\\mathfrak{S}_{2145}"
  end

  test "preserves curly braces not matching manuscript siglum pattern" do
    markdown = "Regular {text} and {ms:S1409} siglum."
    latex = @converter.convert(markdown)

    # Should convert the siglum
    assert_includes latex, "\\mathfrak{S}_{1409}"
    # Regular braces should be preserved (may be escaped by pandoc)
    assert_includes latex, "text"
  end

  # === Raw LaTeX block tests (latex:table and latex:raw directives) ===

  test "passes through raw LaTeX table unchanged" do
    markdown = <<~MARKDOWN
      Some text before.

      <!-- latex:table -->
      \\begin{tabular}{ll}
      A & B \\\\
      C & D \\\\
      \\end{tabular}
      <!-- /latex:table -->

      Some text after.
    MARKDOWN

    latex = @converter.convert(markdown)

    assert_includes latex, "\\begin{tabular}{ll}"
    assert_includes latex, "A & B"
    assert_includes latex, "C & D"
    assert_includes latex, "\\end{tabular}"
    assert_includes latex, "Some text before"
    assert_includes latex, "Some text after"
  end

  test "passes through raw LaTeX with latex:raw directive" do
    markdown = <<~MARKDOWN
      <!-- latex:raw -->
      \\vspace{2cm}
      \\noindent\\textbf{Custom LaTeX}
      <!-- /latex:raw -->
    MARKDOWN

    latex = @converter.convert(markdown)

    assert_includes latex, "\\vspace{2cm}"
    assert_includes latex, "\\noindent\\textbf{Custom LaTeX}"
  end

  test "handles landscape environment in raw LaTeX" do
    markdown = <<~MARKDOWN
      <!-- latex:table -->
      \\begin{landscape}
      \\begin{longtable}{lccc}
      Header1 & Header2 & Header3 & Header4 \\\\
      Data1 & Data2 & Data3 & Data4 \\\\
      \\end{longtable}
      \\end{landscape}
      <!-- /latex:table -->
    MARKDOWN

    latex = @converter.convert(markdown)

    assert_includes latex, "\\begin{landscape}"
    assert_includes latex, "\\end{landscape}"
    assert_includes latex, "\\begin{longtable}"
    assert_includes latex, "\\end{longtable}"
  end

  test "handles multiple raw LaTeX blocks" do
    markdown = <<~MARKDOWN
      First paragraph.

      <!-- latex:table -->
      \\begin{tabular}{l}
      Table 1 \\\\
      \\end{tabular}
      <!-- /latex:table -->

      Middle paragraph.

      <!-- latex:raw -->
      \\clearpage
      <!-- /latex:raw -->

      <!-- latex:table -->
      \\begin{tabular}{l}
      Table 2 \\\\
      \\end{tabular}
      <!-- /latex:table -->

      Last paragraph.
    MARKDOWN

    latex = @converter.convert(markdown)

    assert_includes latex, "Table 1"
    assert_includes latex, "Table 2"
    assert_includes latex, "\\clearpage"
    assert_includes latex, "First paragraph"
    assert_includes latex, "Middle paragraph"
    assert_includes latex, "Last paragraph"
  end

  test "raw LaTeX blocks are not processed by pandoc" do
    markdown = <<~MARKDOWN
      <!-- latex:raw -->
      This has *asterisks* and **double asterisks** that should NOT be converted.
      <!-- /latex:raw -->
    MARKDOWN

    latex = @converter.convert(markdown)

    # The raw content should be preserved as-is, not converted to \emph or \textbf
    assert_includes latex, "*asterisks*"
    assert_includes latex, "**double asterisks**"
    refute_includes latex, "\\emph{asterisks}"
    refute_includes latex, "\\textbf{double asterisks}"
  end

  test "raw LaTeX preserves special characters" do
    markdown = <<~MARKDOWN
      <!-- latex:table -->
      \\begin{tabular}{l}
      Item with \\& ampersand \\\\
      Item with \\% percent \\\\
      Item with \\$ dollar \\\\
      \\end{tabular}
      <!-- /latex:table -->
    MARKDOWN

    latex = @converter.convert(markdown)

    # Special characters should be preserved as-is (already escaped for LaTeX)
    assert_includes latex, "\\&"
    assert_includes latex, "\\%"
    assert_includes latex, "\\$"
  end

  test "raw LaTeX with caption and label" do
    markdown = <<~MARKDOWN
      <!-- latex:table -->
      \\begin{table}[htbp]
      \\centering
      \\caption{My Table Caption}
      \\label{tab:mytable}
      \\begin{tabular}{ll}
      A & B \\\\
      \\end{tabular}
      \\end{table}
      <!-- /latex:table -->
    MARKDOWN

    latex = @converter.convert(markdown)

    assert_includes latex, "\\caption{My Table Caption}"
    assert_includes latex, "\\label{tab:mytable}"
  end

  test "raw LaTeX in footnote mode" do
    markdown = <<~MARKDOWN
      First paragraph.

      <!-- latex:raw -->
      \\textsc{Small Caps Text}
      <!-- /latex:raw -->

      Second paragraph.
    MARKDOWN

    latex = @converter.convert(markdown, for_footnote: true)

    assert_includes latex, "\\textsc{Small Caps Text}"
    assert_includes latex, "\\par"
  end

  test "empty raw LaTeX block produces no output" do
    markdown = <<~MARKDOWN
      Before.

      <!-- latex:raw -->
      <!-- /latex:raw -->

      After.
    MARKDOWN

    latex = @converter.convert(markdown)

    assert_includes latex, "Before"
    assert_includes latex, "After"
    # Should not have any placeholder artifacts
    refute_includes latex, "LATEXBLOCKPLACEHOLDER"
  end

  test "raw LaTeX mixed with manuscript sigla and citations" do
    markdown = <<~MARKDOWN
      The reading in {ms:S1409} is shown below.

      <!-- latex:table -->
      \\begin{tabular}{ll}
      Manuscript & Reading \\\\
      S1409 & devī \\\\
      \\end{tabular}
      <!-- /latex:table -->

      See @smith2020 for discussion.
    MARKDOWN

    latex = @converter.convert(markdown)

    assert_includes latex, "\\mathfrak{S}_{1409}"
    assert_includes latex, "\\begin{tabular}"
    assert_includes latex, "\\cite{smith2020}"
  end

  test "logs extraction of raw LaTeX blocks" do
    markdown = <<~MARKDOWN
      <!-- latex:table -->
      \\begin{tabular}{l}
      Test \\\\
      \\end{tabular}
      <!-- /latex:table -->
    MARKDOWN

    @converter.convert(markdown)

    assert @converter.logs.any? { |log| log[:level] == :info && log[:message].include?("Extracted raw LaTeX") }
  end

  # === LTcaptype wrapper removal tests ===

  test "removes \\def\\LTcaptype{none} wrapper from pandoc output" do
    # Simulate what pandoc generates for tables without captions
    markdown = <<~MARKDOWN
      | A | B |
      |---|---|
      | 1 | 2 |
    MARKDOWN

    latex = @converter.convert(markdown)

    # The wrapper should be removed
    refute_includes latex, "\\def\\LTcaptype{none}"
    # But the table content should remain
    # (pandoc may generate longtable or other format)
  end
end
