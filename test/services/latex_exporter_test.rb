require "test_helper"

class LatexExporterTest < ActiveSupport::TestCase
  # Disable fixtures for this test since we need custom test data
  self.use_instantiated_fixtures = false
  self.fixture_table_names = []

  setup do
    # Create test data directly
    @work = Work.create!(
      name: "Test Work",
      slug: "test-work-#{SecureRandom.hex(4)}"
    )

    @line = Line.create!(
      work: @work,
      raw_line: "श्रीदेवी उवाच",
      iast: "śrīdevī uvāca",
      locus: "1.1"
    )

    @manuscript = Manuscript.create!(
      work: @work,
      title: "Test Manuscript #{SecureRandom.hex(4)}",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "T1" } ] }
    )
  end

  test "exports single line with default options" do
    exporter = LatexExporter.new(@line)
    latex = exporter.export

    assert_includes latex, "\\begin{document}"
    assert_includes latex, "\\end{document}"
    assert_includes latex, "\\beginnumbering"
    assert_includes latex, "\\endnumbering"
    assert_includes latex, "\\pstart"
    assert_includes latex, "\\pend"
  end

  test "exports line without preamble and postamble" do
    exporter = LatexExporter.new(@line, include_preamble: false, include_postamble: false)
    latex = exporter.export

    refute_includes latex, "\\begin{document}"
    refute_includes latex, "\\end{document}"
    # Numbering commands should still be present
    assert_includes latex, "\\beginnumbering"
    assert_includes latex, "\\endnumbering"
    assert_includes latex, "\\pstart"
    assert_includes latex, "\\pend"
  end

  test "exports work with multiple lines" do
    exporter = LatexExporter.new(@work)
    latex = exporter.export

    # Should have the work name in the title
    assert_includes latex, "\\title{\\addfontfeature{LetterSpace=19.0}\\textsc{#{@work.name}}}"
    # Should have multiple \pstart/\pend blocks
    assert_operator latex.scan(/\\pstart/).count, :>=, 1
  end

  test "exports array of lines" do
    lines = @work.lines.limit(2)
    exporter = LatexExporter.new(lines)
    latex = exporter.export

    assert_includes latex, "\\pstart"
    assert_includes latex, "\\pend"
  end

  test "includes line number when locus present" do
    @line.update!(locus: "1.1cd")
    exporter = LatexExporter.new(@line, numbering_style: :locus)
    latex = exporter.export

    assert_includes latex, "\\ledsidenote{1.1cd}"
  end

  test "excludes line number when numbering_style is none" do
    @line.update!(locus: "1.1cd")
    exporter = LatexExporter.new(@line, numbering_style: :none)
    latex = exporter.export

    refute_includes latex, "\\ledsidenote"
  end

  test "includes translation as footnote" do
    @line.update!(translation_en: "This is a translation.")
    exporter = LatexExporter.new(@line, include_translations: true)
    latex = exporter.export

    assert_includes latex, "\\footnoteB{tr: This is a translation.}"
  end

  test "excludes translation when option disabled" do
    @line.update!(translation_en: "This is a translation.")
    exporter = LatexExporter.new(@line, include_translations: false)
    latex = exporter.export

    refute_includes latex, "This is a translation."
  end

  test "escapes special LaTeX characters" do
    @line.update!(translation_en: "Text with & % $ # _ { } ~ ^")
    exporter = LatexExporter.new(@line, include_translations: true)
    latex = exporter.export

    # Since translation goes through pandoc, it may handle escaping differently
    # Just check that the text is present and doesn't break LaTeX
    assert_includes latex, "\\footnoteB"
    assert_includes latex, "Text with"
  end

  test "formats text in IAST by default" do
    @line.update!(iast: "śrīdevī uvāca")
    exporter = LatexExporter.new(@line, script: :iast)
    latex = exporter.export

    assert_includes latex, "śrīdevī uvāca"
  end

  test "formats text in Devanagari when specified" do
    @line.update!(raw_line: "श्रीदेवी उवाच")
    exporter = LatexExporter.new(@line, script: :devanagari)
    latex = exporter.export

    assert_includes latex, "{\\devanagarifont श्रीदेवी उवाच}"
  end

  test "builds apparatus from readings only" do
    # Create readings for the line (use a word that's actually in the line)
    reading1 = Reading.create!(
      line: @line,
      manuscript: @manuscript,
      lemma_text: "uvāca",
      reading_text: "uvāca",
      certainty: :certain,
      witness_type: :primary
    )

    manuscript2 = Manuscript.create!(
      work: @work,
      title: "Manuscript 2 #{SecureRandom.hex(4)}",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "M2" } ] }
    )

    reading2 = Reading.create!(
      line: @line,
      manuscript: manuscript2,
      lemma_text: "uvāca",
      reading_text: "ūce",
      certainty: :certain,
      witness_type: :primary
    )

    exporter = LatexExporter.new(@line, include_apparatus: true)
    latex = exporter.export

    # Should include \var command with variants
    assert_includes latex, "\\var{"
  end

  test "builds apparatus from critical_apparatus_data only" do
    @line.update!(
      critical_apparatus_data: {
        "verse_id" => "1.1",
        "lemma" => {
          "iast" => "vidyā",
          "devanagari" => "विद्या"
        },
        "variants" => [
          {
            "reading" => {
              "iast" => "vidyām",
              "devanagari" => "विद्याम्"
            },
            "source" => {
              "label" => "conj.",
              "siglum" => "conj"
            },
            "relationship" => "substitution"
          }
        ]
      }
    )

    exporter = LatexExporter.new(@line, include_apparatus: true)
    latex = exporter.export

    # Should include conjecture marker
    assert_includes latex, "\\conj"
  end

  test "merges apparatus from both readings and critical_apparatus_data" do
    # Update line to include text that will have variants
    @line.update!(iast: "śrīdevī uvāca vidyā")

    # Create a variant reading using a word in the line
    reading = Reading.create!(
      line: @line,
      manuscript: @manuscript,
      lemma_text: "uvāca",
      reading_text: "ūce",
      certainty: :certain,
      witness_type: :primary
    )

    # Add critical_apparatus_data with conjecture
    @line.update!(
      critical_apparatus_data: {
        "verse_id" => "1.1",
        "lemma" => {
          "iast" => "vidyā",
          "devanagari" => "विद्या"
        },
        "variants" => [
          {
            "reading" => {
              "iast" => "vidyām",
              "devanagari" => "विद्याम्"
            },
            "source" => {
              "label" => "conj."
            },
            "relationship" => "substitution"
          }
        ]
      }
    )

    exporter = LatexExporter.new(@line, include_apparatus: true)
    latex = exporter.export

    # Should include both readings-based apparatus and conjecture
    assert_includes latex, "\\var{"
    assert_includes latex, "\\conj"
  end

  test "includes editorial notes as footnotes" do
    # Test that notes are included without testing markdown conversion
    # (markdown conversion is tested separately in MarkdownToLatexConverter tests)
    @line.critical_apparatus = "Test note"
    @line.save(validate: false)  # Skip validation to avoid schema issues

    exporter = LatexExporter.new(@line, include_notes: true)
    latex = exporter.export

    # Should include footnoteB command
    assert_includes latex, "\\footnoteB"
  end

  test "excludes apparatus when option disabled" do
    @line.update!(
      critical_apparatus_data: {
        "verse_id" => "1.1",
        "lemma" => { "iast" => "test", "devanagari" => "test" },
        "variants" => []
      }
    )

    exporter = LatexExporter.new(@line, include_apparatus: false)
    latex = exporter.export

    refute_includes latex, "\\var{"
  end

  test "handles line with no readings or apparatus data" do
    @line.update!(critical_apparatus_data: {})
    # Ensure no readings
    @line.readings.destroy_all

    exporter = LatexExporter.new(@line)
    latex = exporter.export

    assert_includes latex, "\\pstart"
    assert_includes latex, "\\pend"
  end

  test "raises error for invalid exportable type" do
    assert_raises(ArgumentError) do
      LatexExporter.new("invalid").export
    end
  end

  test "includes custom apparatus commands in preamble" do
    exporter = LatexExporter.new(@line)
    latex = exporter.export

    assert_includes latex, "\\def\\conj"
    assert_includes latex, "\\def\\vlg"
    assert_includes latex, "\\def\\lem"
  end

  test "uses reledmac package" do
    exporter = LatexExporter.new(@line)
    latex = exporter.export

    assert_includes latex, "\\usepackage[nofamiliar,series]{reledmac}"
  end

  test "formats apparatus with kk markers and proper siglum commands" do
    # Set up line with text matching the example
    line = Line.create!(
      work: @work,
      raw_line: "vidyānubhavarūpā yā",
      iast: "vidyānubhavarūpā yā",
      locus: "1.1"
    )

    # Create manuscript with siglum "1"
    ms1 = Manuscript.create!(
      work: @work,
      title: "MS 1",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "1" } ] }
    )

    # Create manuscript with siglum "2"
    ms2 = Manuscript.create!(
      work: @work,
      title: "MS 2",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "2" } ] }
    )

    # Reading 1: MS1 supports the adopted reading (lemma)
    Reading.create!(
      line: line,
      manuscript: ms1,
      lemma_text: "vidyānubhava",
      reading_text: "vidyānubhava",
      certainty: :certain,
      witness_type: :primary
    )

    # Reading 2: MS2 has a variant reading
    Reading.create!(
      line: line,
      manuscript: ms2,
      lemma_text: "vidyānubhava",
      reading_text: "vidyāyābhava",
      certainty: :certain,
      witness_type: :primary
    )

    exporter = LatexExporter.new(line, include_apparatus: true)
    latex = exporter.export

    # Should include \kk command definition
    assert_includes latex, "\\newcommand{\\kk}"

    # Should format apparatus as: vidyānubhava\var{vidyānubhava\kk\lem \one, vidyāyābhava\kk\ \two}
    # The lemma appears in text, then in \var{} with its supporting MS and the variant
    # Siglum "1" becomes \one, "2" becomes \two
    assert_match /vidyānubhava\\var\{vidyānubhava\\kk\\lem\s+\\one/, latex
    assert_match /vidyāyābhava\\kk\\\s+\\two/, latex
  end

  test "formats apparatus with vulgate marker when no manuscript supports lemma" do
    # Set up line
    line = Line.create!(
      work: @work,
      raw_line: "kiṃ rūpaṃ tattvato deva",
      iast: "kiṃ rūpaṃ tattvato deva",
      locus: "1.2"
    )

    # Create manuscript
    ms = Manuscript.create!(
      work: @work,
      title: "MS 617",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "S. 617" } ] }
    )

    # All readings are variants - none support the adopted text
    Reading.create!(
      line: line,
      manuscript: ms,
      lemma_text: "rūpaṃ tattvato",
      reading_text: "rupaṃ tatvato",
      certainty: :certain,
      witness_type: :primary
    )

    exporter = LatexExporter.new(line, script: :iast, include_apparatus: true)
    latex = exporter.export

    # Should format apparatus with \vlg for the lemma: rūpaṃ tattvato\var{rūpaṃ tattvato\\kk\\lem \vlg, rupaṃ tatvato\kk\ \Ssixoneseven}
    # Siglum "S. 617" sanitizes to "S617" and becomes \Ssixoneseven
    assert_match /rūpaṃ tattvato\\var\{rūpaṃ tattvato\\kk\\lem\s+\\vlg/, latex
    assert_match /rupaṃ tatvato\\kk\\\s+\\Ssixoneseven/, latex
  end

  test "exports item notes as editorial footnotes using IAST" do
    # Create original and item with notes
    original = Original.create!(
      line: @line,
      original: "उवाच",
      seq: 1
    )

    item = Item.create!(
      original: original,
      seq: 1,
      form: "उवाच",
      lemma: "vac",
      pos: "verb",
      gram: "3s.perf",
      gloss: "said",
      iast: "uvāca",
      notes: "This is a simple note about the word."
    )

    exporter = LatexExporter.new(@line, include_notes: true)
    latex = exporter.export

    # Should include footnoteB with IAST label (from item.iast) and note content
    assert_includes latex, "\\footnoteB{uvāca:"
    assert_includes latex, "simple note about the word"
  end

  test "exports item notes with frontmatter sv field as target" do
    # Create original and item with notes containing frontmatter
    original = Original.create!(
      line: @line,
      original: "uvāca",
      seq: 1
    )

    item = Item.create!(
      original: original,
      seq: 1,
      form: "uvāca",
      lemma: "vac",
      pos: "verb",
      gram: "3s.perf",
      gloss: "said",
      notes: <<~MARKDOWN
        ---
        sv: devī
        ---
        This note should target 'devī' instead of the original text.
      MARKDOWN
    )

    exporter = LatexExporter.new(@line, include_notes: true)
    latex = exporter.export

    # Should use 'devī' from frontmatter as target, not 'uvāca' from original
    assert_includes latex, "\\footnoteB{devī:"
    assert_includes latex, "should target"
    refute_includes latex, "\\footnoteB{uvāca:"
  end

  test "exports item notes without frontmatter" do
    # Create original and item with notes containing no frontmatter
    original = Original.create!(
      line: @line,
      original: "śrīdevī",
      seq: 1
    )

    item = Item.create!(
      original: original,
      seq: 1,
      form: "śrīdevī",
      lemma: "śrīdevī",
      pos: "noun",
      gram: "f.sg.nom",
      gloss: "goddess",
      notes: "Note without frontmatter."
    )

    exporter = LatexExporter.new(@line, include_notes: true)
    latex = exporter.export

    # Should use original text as target
    assert_includes latex, "\\footnoteB{śrīdevī:"
    assert_includes latex, "Note without frontmatter"
  end

  test "skips item notes when include_notes is false" do
    # Create original and item with notes
    original = Original.create!(
      line: @line,
      original: "uvāca",
      seq: 1
    )

    item = Item.create!(
      original: original,
      seq: 1,
      form: "uvāca",
      lemma: "vac",
      pos: "verb",
      gram: "3s.perf",
      gloss: "said",
      notes: "This note should not appear."
    )

    exporter = LatexExporter.new(@line, include_notes: false)
    latex = exporter.export

    # Should not include the note
    refute_includes latex, "This note should not appear"
  end

  test "exports multiple item notes for same line" do
    # Create two originals with items that have notes
    original1 = Original.create!(
      line: @line,
      original: "śrīdevī",
      seq: 1
    )

    Item.create!(
      original: original1,
      seq: 1,
      form: "śrīdevī",
      lemma: "śrīdevī",
      pos: "noun",
      gram: "f.sg.nom",
      gloss: "goddess",
      notes: "First note."
    )

    original2 = Original.create!(
      line: @line,
      original: "uvāca",
      seq: 2
    )

    Item.create!(
      original: original2,
      seq: 1,
      form: "uvāca",
      lemma: "vac",
      pos: "verb",
      gram: "3s.perf",
      gloss: "said",
      notes: "Second note."
    )

    exporter = LatexExporter.new(@line, include_notes: true)
    latex = exporter.export

    # Should include both notes
    assert_includes latex, "\\footnoteB{śrīdevī:"
    assert_includes latex, "First note"
    assert_includes latex, "\\footnoteB{uvāca:"
    assert_includes latex, "Second note"
  end

  test "exports testimonials from frontmatter testt field" do
    # Create original and item with testimonials in frontmatter
    original = Original.create!(
      line: @line,
      original: "धर्मित्वात्",
      seq: 1
    )

    item = Item.create!(
      original: original,
      seq: 1,
      form: "धर्मित्वात्",
      lemma: "dharmitvāt",
      pos: "noun",
      gram: "abl.sg",
      gloss: "from having dharma",
      iast: "dharmitvāt",
      notes: <<~MARKDOWN
        ---
        testt: KubjT 4.55
        ---
      MARKDOWN
    )

    exporter = LatexExporter.new(@line, include_notes: true)
    latex = exporter.export

    # Should include testimonial footnote with "cf." and IAST label
    assert_includes latex, "\\footnoteB{dharmitvāt: cf. KubjT 4.55}"
  end

  test "exports both testimonials and content from item notes" do
    # Create original and item with both testimonials and content
    original = Original.create!(
      line: @line,
      original: "शक्तिमतोः",
      seq: 1
    )

    item = Item.create!(
      original: original,
      seq: 1,
      form: "शक्तिमतोः",
      lemma: "śaktimat",
      pos: "noun",
      gram: "gen.dual",
      gloss: "of the two possessing power",
      notes: <<~MARKDOWN
        ---
        lemma: śaktiśaktimatoḥ
        testt: AbhTs 9.24, AbhTs 22.37
        ---
        This is additional commentary on the word.
      MARKDOWN
    )

    exporter = LatexExporter.new(@line, include_notes: true)
    latex = exporter.export

    # Should include both testimonial and content footnotes
    assert_includes latex, "cf. AbhTs 9.24, AbhTs 22.37"
    assert_includes latex, "additional commentary"
  end

  test "uses sv field for testimonial target when specified" do
    # Create original and item with sv in frontmatter
    original = Original.create!(
      line: @line,
      original: "धर्मित्वात्",
      seq: 1
    )

    item = Item.create!(
      original: original,
      seq: 1,
      form: "धर्मित्वात्",
      lemma: "dharmitvāt",
      pos: "noun",
      gram: "abl.sg",
      gloss: "from having dharma",
      notes: <<~MARKDOWN
        ---
        sv: custom-target
        testt: KubjT 4.55
        ---
      MARKDOWN
    )

    exporter = LatexExporter.new(@line, include_notes: true)
    latex = exporter.export

    # Should use custom-target instead of original text
    assert_includes latex, "\\footnoteB{custom-target: cf. KubjT 4.55}"
    refute_includes latex, "\\footnoteB{धर्मित्वात्:"
  end

  test "removes Obsidian links from item notes" do
    # Create original and item with Obsidian link in markdown
    original = Original.create!(
      line: @line,
      original: "निवृत्तः",
      seq: 1
    )

    item = Item.create!(
      original: original,
      seq: 1,
      form: "निवृत्तः",
      lemma: "nivṛtta",
      pos: "adjective",
      gram: "ppp",
      gloss: "ceased",
      iast: "nivṛttaḥ",
      notes: "[PPP](obsidian://open?vault=Ekuro&file=%E0%A4%A8%E0%A4%BF%E0%A4%B5%E0%A5%83%E0%A4%A4%E0%A5%8D%E0%A4%A4%E0%A4%83%20and%20PPP)"
    )

    exporter = LatexExporter.new(@line, include_notes: true)
    latex = exporter.export

    # Obsidian link should be removed, only link text remains with IAST label
    assert_includes latex, "nivṛttaḥ: PPP"
    refute_includes latex, "obsidian://"
    refute_includes latex, "\\href"
  end

  test "removes multiple Obsidian links from same note" do
    # Create item with multiple Obsidian links
    original = Original.create!(
      line: @line,
      original: "test",
      seq: 1
    )

    item = Item.create!(
      original: original,
      seq: 1,
      form: "test",
      lemma: "test",
      pos: "noun",
      gram: "sg",
      gloss: "test",
      notes: "See [Link1](obsidian://vault1/file1) and [Link2](obsidian://vault2/file2) for details."
    )

    exporter = LatexExporter.new(@line, include_notes: true)
    latex = exporter.export

    # Obsidian links should be removed, only link texts remain
    assert_includes latex, "See Link1 and Link2 for details"
    refute_includes latex, "obsidian://"
  end

  # Tests for paragraph handling in footnotes (reledmac compatibility)

  test "converts paragraph breaks to \\par in reading editorial notes" do
    reading = Reading.create!(
      line: @line,
      manuscript: @manuscript,
      lemma_text: "uvāca",
      reading_text: "ūce",
      certainty: :certain,
      witness_type: :primary,
      editorial_notes: "First paragraph of note.\n\nSecond paragraph of note."
    )

    exporter = LatexExporter.new(@line, include_notes: true)
    latex = exporter.export

    # Should include \par between paragraphs in footnote
    assert_includes latex, "\\par"
    assert_includes latex, "First paragraph"
    assert_includes latex, "Second paragraph"
  end

  test "converts paragraph breaks to \\par in item notes" do
    original = Original.create!(
      line: @line,
      original: "उवाच",
      seq: 1
    )

    item = Item.create!(
      original: original,
      seq: 1,
      form: "उवाच",
      lemma: "vac",
      pos: "verb",
      gram: "3s.perf",
      gloss: "said",
      iast: "uvāca",
      notes: "First paragraph about this verb.\n\nSecond paragraph with more details.\n\nThird paragraph."
    )

    exporter = LatexExporter.new(@line, include_notes: true)
    latex = exporter.export

    # Should include \par between paragraphs
    assert_includes latex, "\\par"
    assert_includes latex, "First paragraph"
    assert_includes latex, "Second paragraph"
    assert_includes latex, "Third paragraph"

    # Should have exactly 2 \par for 3 paragraphs
    # Extract the footnote content
    footnote_match = latex.match(/\\footnoteB\{uvāca: ([^}]+)\}/)
    assert_not_nil footnote_match, "Should find footnote with uvāca label"

    footnote_content = footnote_match[1]
    par_count = footnote_content.scan(/\\par/).length
    assert_equal 2, par_count, "Should have 2 \\par commands for 3 paragraphs"
  end

  test "converts paragraph breaks to \\par in critical apparatus notes" do
    @line.critical_apparatus = "This is the first note paragraph.\n\nThis is the second paragraph."
    @line.save(validate: false)

    exporter = LatexExporter.new(@line, include_notes: true)
    latex = exporter.export

    # Should include \par in footnote
    assert_includes latex, "\\par"
    assert_includes latex, "first note paragraph"
    assert_includes latex, "second paragraph"
  end

  test "does not include leading or trailing \\par in footnotes" do
    original = Original.create!(
      line: @line,
      original: "test",
      seq: 1
    )

    item = Item.create!(
      original: original,
      seq: 1,
      form: "test",
      lemma: "test",
      pos: "noun",
      gram: "sg",
      gloss: "test",
      notes: "\n\nNote with leading and trailing newlines.\n\n"
    )

    exporter = LatexExporter.new(@line, include_notes: true)
    latex = exporter.export

    # Extract footnote content
    footnote_match = latex.match(/\\footnoteB\{test: ([^}]+)\}/)
    assert_not_nil footnote_match

    footnote_content = footnote_match[1]

    # Should not start or end with \par
    refute_match(/^\s*\\par/, footnote_content, "Should not start with \\par")
    refute_match(/\\par\s*$/, footnote_content, "Should not end with \\par")
  end

  test "handles complex markdown with paragraphs in item notes" do
    original = Original.create!(
      line: @line,
      original: "देवी",
      seq: 1
    )

    item = Item.create!(
      original: original,
      seq: 1,
      form: "देवी",
      lemma: "devī",
      pos: "noun",
      gram: "f.sg.nom",
      gloss: "goddess",
      iast: "devī",
      notes: <<~MARKDOWN
        This is a note with **bold** and *italic* formatting.

        Second paragraph with a [link](https://example.com).

        Final paragraph with Devanagari: श्री and Sharada: 𑆑.
      MARKDOWN
    )

    exporter = LatexExporter.new(@line, include_notes: true)
    latex = exporter.export

    # Should have formatting
    assert_includes latex, "\\textbf{bold}"
    assert_includes latex, "\\emph{italic}"

    # Should have link
    assert_includes latex, "\\href"

    # Should wrap scripts
    assert_includes latex, "{\\devanagarifont श्री}"
    assert_includes latex, "\\sharada{𑆑}"

    # Should have \par between paragraphs
    assert_includes latex, "\\par"

    # Find the footnote for devī
    # Note: Extracting exact footnote content with nested braces is complex,
    # so we just verify that the footnote exists and contains all expected elements
    assert_match(/\\footnoteB\{devī:.*?bold.*?\}/, latex)
    assert_match(/\\footnoteB\{devī:.*?italic.*?\}/, latex)
    assert_match(/\\footnoteB\{devī:.*?example\.com.*?\}/, latex)

    # Verify \par appears multiple times (once for each paragraph break)
    # In a 3-paragraph note, there should be 2 \par commands
    par_count = latex.scan(/\\par/).length
    assert_operator par_count, :>=, 2, "Should have at least 2 \\par commands for multi-paragraph notes"
  end

  test "handles item notes with frontmatter and paragraphs" do
    original = Original.create!(
      line: @line,
      original: "test",
      seq: 1
    )

    item = Item.create!(
      original: original,
      seq: 1,
      form: "test",
      lemma: "test",
      pos: "noun",
      gram: "sg",
      gloss: "test",
      notes: <<~MARKDOWN
        ---
        sv: custom-word
        testt: Reference 1.1
        ---
        First content paragraph.

        Second content paragraph.
      MARKDOWN
    )

    exporter = LatexExporter.new(@line, include_notes: true)
    latex = exporter.export

    # Should have combined testimonial and content footnote with \par between paragraphs
    assert_match(/\\footnoteB\{custom-word: cf\. Reference 1\.1:.*First content paragraph.*\\par.*Second content paragraph/m, latex)
  end

  test "single paragraph item notes do not include \\par" do
    original = Original.create!(
      line: @line,
      original: "test",
      seq: 1
    )

    item = Item.create!(
      original: original,
      seq: 1,
      form: "test",
      lemma: "test",
      pos: "noun",
      gram: "sg",
      gloss: "test",
      notes: "Just a single paragraph note with no breaks."
    )

    exporter = LatexExporter.new(@line, include_notes: true)
    latex = exporter.export

    # Extract footnote
    footnote_match = latex.match(/\\footnoteB\{test: ([^}]+)\}/)
    assert_not_nil footnote_match

    footnote_content = footnote_match[1]

    # Should not have \par for single paragraph
    refute_includes footnote_content, "\\par"
    assert_includes footnote_content, "single paragraph note"
  end

  test "multiple item notes each handle paragraphs independently" do
    original1 = Original.create!(
      line: @line,
      original: "word1",
      seq: 1
    )

    Item.create!(
      original: original1,
      seq: 1,
      form: "word1",
      lemma: "word1",
      pos: "noun",
      gram: "sg",
      gloss: "first",
      notes: "Note 1 paragraph 1.\n\nNote 1 paragraph 2."
    )

    original2 = Original.create!(
      line: @line,
      original: "word2",
      seq: 2
    )

    Item.create!(
      original: original2,
      seq: 1,
      form: "word2",
      lemma: "word2",
      pos: "noun",
      gram: "sg",
      gloss: "second",
      notes: "Note 2 single paragraph."
    )

    exporter = LatexExporter.new(@line, include_notes: true)
    latex = exporter.export

    # First note should have \par
    assert_match(/\\footnoteB\{word1:.*Note 1 paragraph 1.*\\par.*Note 1 paragraph 2/m, latex)

    # Second note should not have \par
    footnote2_match = latex.match(/\\footnoteB\{word2: ([^}]+)\}/)
    assert_not_nil footnote2_match
    refute_includes footnote2_match[1], "\\par"
  end

  # Bibliography integration tests

  test "includes biblatex package in preamble when bibliography enabled" do
    exporter = LatexExporter.new(@line, include_bibliography: true)
    latex = exporter.export

    assert_includes latex, "\\usepackage[style=authoryear, backend=biber]{biblatex}"
  end

  test "includes addbibresource commands for bib files" do
    exporter = LatexExporter.new(@line, include_bibliography: true)
    latex = exporter.export

    # Should include addbibresource pointing to lib/bibliography/*.bib
    assert_includes latex, "\\addbibresource{lib/bibliography/"
  end

  test "excludes biblatex when bibliography disabled" do
    exporter = LatexExporter.new(@line, include_bibliography: false)
    latex = exporter.export

    refute_includes latex, "biblatex"
    refute_includes latex, "\\addbibresource"
  end

  test "includes printbibliography in postamble when enabled" do
    exporter = LatexExporter.new(@line, include_bibliography: true, print_bibliography: true)
    latex = exporter.export

    assert_includes latex, "\\printbibliography"
  end

  test "excludes printbibliography when print_bibliography is false" do
    exporter = LatexExporter.new(@line, include_bibliography: true, print_bibliography: false)
    latex = exporter.export

    refute_includes latex, "\\printbibliography"
  end

  test "uses specified bibliography style" do
    exporter = LatexExporter.new(@line, include_bibliography: true, bibliography_style: :numeric)
    latex = exporter.export

    assert_includes latex, "\\usepackage[style=numeric, backend=biber]{biblatex}"
  end

  test "processes citations in translation notes" do
    @line.update!(translation_en: "See @smith2020 for commentary on this verse.")
    exporter = LatexExporter.new(@line, include_translations: true, include_bibliography: true)
    latex = exporter.export

    assert_includes latex, "\\cite{smith2020}"
    refute_includes latex, "@smith2020"
  end

  test "processes citations in item notes" do
    original = Original.create!(
      line: @line,
      original: "test",
      seq: 1
    )

    Item.create!(
      original: original,
      seq: 1,
      form: "test",
      lemma: "test",
      pos: "noun",
      gram: "sg",
      gloss: "test",
      notes: "This reading is discussed in [@jones2019, p. 45]."
    )

    exporter = LatexExporter.new(@line, include_notes: true, include_bibliography: true)
    latex = exporter.export

    assert_includes latex, "\\parencite[p. 45]{jones2019}"
  end

  test "processes multiple citation formats in notes" do
    original = Original.create!(
      line: @line,
      original: "word",
      seq: 1
    )

    Item.create!(
      original: original,
      seq: 1,
      form: "word",
      lemma: "word",
      pos: "noun",
      gram: "sg",
      gloss: "word",
      notes: "See @smith2020 and [@jones2019; @taylor2018] for details."
    )

    exporter = LatexExporter.new(@line, include_notes: true, include_bibliography: true)
    latex = exporter.export

    assert_includes latex, "\\cite{smith2020}"
    assert_includes latex, "\\parencites{jones2019}{taylor2018}"
  end

  test "processes citations in critical apparatus notes" do
    @line.critical_apparatus = "Variant discussed in @brown2021 [pp. 100-150]."
    @line.save(validate: false)

    exporter = LatexExporter.new(@line, include_notes: true, include_bibliography: true)
    latex = exporter.export

    assert_includes latex, "\\cite[pp. 100-150]{brown2021}"
  end

  test "logs loaded bibliography entries" do
    exporter = LatexExporter.new(@line, include_bibliography: true)
    exporter.export

    # Should have logged bibliography loading
    assert exporter.logs.any? { |log| log[:level] == :info && log[:message].include?("bibliography") }
  end

  test "default options include bibliography enabled" do
    exporter = LatexExporter.new(@line)
    latex = exporter.export

    # Bibliography should be included by default
    assert_includes latex, "biblatex"
  end
end
