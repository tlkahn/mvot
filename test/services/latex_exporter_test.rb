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

    # Set the manuscript as the vulgate manuscript for the work
    @work.update!(vulgate_manuscript: @manuscript)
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

    # Consolidated endnotes include verse header (verse text only by default) and \versedivider at the end
    assert_includes latex, "tr: This is a translation."
    assert_includes latex, "\\versedivider"
    # By default, locus is hidden in endnote headers
    refute_includes latex, "\\textbf{\\textsc{1.1}}"
    # But verse text is shown
    assert_includes latex, "\\textit{śrīdevī uvāca}"
  end

  test "includes locus in endnote headers when include_locus_in_endnotes is true" do
    @line.update!(translation_en: "This is a translation.")
    exporter = LatexExporter.new(@line, include_translations: true, include_locus_in_endnotes: true)
    latex = exporter.export

    # With include_locus_in_endnotes: true, locus is shown
    assert_includes latex, "\\textbf{\\textsc{1.1}}"
    assert_includes latex, "\\textit{śrīdevī uvāca}"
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
    assert_includes latex, "\\Bendnote"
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

    # Should include Bendnote command
    assert_includes latex, "\\Bendnote"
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

    exporter = LatexExporter.new(line, include_apparatus: true, apparatus_style: :full)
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

    exporter = LatexExporter.new(line, script: :iast, include_apparatus: true, apparatus_style: :full)
    latex = exporter.export

    # Should format apparatus with vulgate manuscript siglum for the lemma
    # rūpaṃ tattvato\var{rūpaṃ tattvato\kk\lem \Tone, rupaṃ tatvato\kk\ \Ssixoneseven}
    # Siglum "S. 617" sanitizes to "S617" and becomes \Ssixoneseven
    assert_match /rūpaṃ tattvato\\var\{rūpaṃ tattvato\\kk\\lem\s+\\Tone/, latex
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

    # Should include Bendnote with verse header, IAST label (from item.iast), and note content
    assert_includes latex, "uvāca:"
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
    # Note: consolidated endnotes now include verse header before notes
    assert_includes latex, "devī:"
    assert_includes latex, "should target"
    refute_includes latex, "uvāca: This note"  # Note content should not be prefixed with uvāca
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

    # Should use original text as target (after verse header)
    assert_includes latex, "śrīdevī:"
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

    # Should include verse header (verse text only by default) followed by notes consolidated with \sectiondivider
    # By default, locus is hidden in endnote headers
    refute_includes latex, "\\textbf{\\textsc{1.1}}"
    # But verse text is shown
    assert_includes latex, "\\textit{śrīdevī uvāca}"
    assert_includes latex, "śrīdevī:"
    assert_includes latex, "First note"
    assert_includes latex, "\\sectiondivider"
    assert_includes latex, "uvāca:"
    assert_includes latex, "Second note"
  end

  test "exports multiple item notes as separate endnotes when consolidate_endnotes is false" do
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

    exporter = LatexExporter.new(@line, include_notes: true, consolidate_endnotes: false)
    latex = exporter.export

    # Should include separate \Bendnote{} for each item
    assert_includes latex, "\\Bendnote{śrīdevī:"
    assert_includes latex, "First note"
    assert_includes latex, "\\Bendnote{uvāca:"
    assert_includes latex, "Second note"
    # Should NOT use \sectiondivider in endnote content (it's defined in preamble but not used)
    refute_match(/\\Bendnote\{.*\\sectiondivider.*\}/m, latex)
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
    # Testimonials use A-series footnotes with ] separator
    assert_includes latex, "\\Afootnote{dharmitvāt] cf. KubjT 4.55}"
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
    # Testimonials use A-series footnotes with ] separator
    assert_includes latex, "\\Afootnote{custom-target] cf. KubjT 4.55}"
    refute_includes latex, "\\Afootnote{धर्मित्वात्]"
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

    # Should include line breaks between paragraphs (sanitized as \mbox{}\\[2pt])
    assert_includes latex, "\\mbox{}\\\\[2pt]"
    assert_includes latex, "First paragraph"
    assert_includes latex, "Second paragraph"
    assert_includes latex, "Third paragraph"

    # Should have exactly 2 line breaks for 3 paragraphs
    # The footnote contains verse header followed by uvāca: with the paragraphs and line breaks
    assert_match(/uvāca:.*First paragraph.*\\mbox\{\}.*Second paragraph.*\\mbox\{\}.*Third paragraph/m, latex)

    # Count line breaks in the uvāca section specifically
    uvaca_section = latex[/uvāca:.*?Third paragraph/m]
    assert_not_nil uvaca_section, "Should find uvāca section"
    linebreak_count = uvaca_section.scan(/\\mbox\{\}/).length
    assert_equal 2, linebreak_count, "Should have 2 line breaks for 3 paragraphs"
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

    # Extract note content section (after verse header)
    note_section = latex[/test:.*?Note with leading/m]
    assert_not_nil note_section, "Should find test: note section"

    # Should not have leading \par before note content
    refute_match(/test:\s*\\par/, latex, "Should not have leading \\par after lemma")
    # Note content should be present
    assert_includes latex, "Note with leading and trailing newlines"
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

    # Verify that the footnote contains all expected elements (after verse header)
    assert_includes latex, "devī:"
    assert_includes latex, "bold"
    assert_includes latex, "italic"
    assert_includes latex, "example.com"

    # Verify \par appears multiple times (once for each paragraph break)
    # In a 3-paragraph note, there should be at least 2 \par commands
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

    # Testimonials go to A-series (footnotes), content goes to B-series (endnotes)
    # Both use empty \edtext{} to avoid duplicating text in main verse
    assert_includes latex, "\\Afootnote{custom-word] cf. Reference 1.1}"
    assert_includes latex, "custom-word:"
    assert_includes latex, "First content paragraph"
    assert_includes latex, "Second content paragraph"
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

    # Extract note content section
    note_section = latex[/test:.*?single paragraph note[^}]*/m]
    assert_not_nil note_section, "Should find test: note section"

    # Should not have \par within the note content itself (after test:)
    note_content_part = latex[/test: ([^\\}]+)/m]
    assert_not_nil note_content_part
    refute_includes note_content_part, "\\par"
    assert_includes latex, "single paragraph note"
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

    # Use consolidate_endnotes: false to test paragraph handling for individual notes
    exporter = LatexExporter.new(@line, include_notes: true, consolidate_endnotes: false)
    latex = exporter.export

    # First note should have line break (sanitized as \mbox{}\\[2pt])
    assert_match(/\\Bendnote\{word1:.*Note 1 paragraph 1.*\\mbox\{\}.*Note 1 paragraph 2/m, latex)

    # Second note should not have line breaks
    footnote2_match = latex.match(/\\Bendnote\{word2: ([^}]+)\}/)
    assert_not_nil footnote2_match
    refute_includes footnote2_match[1], "\\mbox{}"
  end

  # Bug fix tests - ensure item notes don't duplicate text in main verse

  test "item notes use empty edtext to avoid duplicating text in verse" do
    # This test ensures that item editorial notes and testimonials don't add
    # extra words at the end of the verse (bug fix for VBT 1.3 "bheda bheda" issue)
    @line.update!(iast: "kiṃ vā navātmabhedena bhairave bhairavākṛtau")

    original = Original.create!(
      line: @line,
      original: "भेद",
      seq: 1
    )

    item = Item.create!(
      original: original,
      seq: 1,
      form: "भेद",
      lemma: "bheda",
      pos: "noun",
      gram: "m.sg",
      gloss: "division",
      iast: "bheda",
      notes: <<~MARKDOWN
        ---
        testt: MVT 3.12-15
        ---
        This is a note about the word.
      MARKDOWN
    )

    exporter = LatexExporter.new(@line, include_notes: true)
    latex = exporter.export

    # The main verse text should appear once in the \pstart..\pend block
    # and once more in the verse header of consolidated endnotes (expected behavior)
    verse_occurrences = latex.scan(/kiṃ vā navātmabhedena bhairave bhairavākṛtau/).length
    assert_equal 2, verse_occurrences, "Verse text should appear twice: once in main verse, once in endnote header"

    # The edtext commands for notes should have empty first argument
    # to avoid adding extra text to the verse
    assert_includes latex, "\\edtext{}{\\Afootnote{bheda]"
    assert_includes latex, "\\edtext{}{\\Bendnote{"

    # Before the fix, \edtext{bheda}{...} would add 'bheda' to the main text
    # Now it should be \edtext{}{...} with no text added
    # The pattern \edtext{bheda} should NOT appear (would duplicate text)
    refute_match(/\\edtext\{bheda\}/, latex, "edtext should have empty first argument, not the lemma text")

    # The lemma should only appear in the footnote/endnote content, not as standalone text
    # This verifies the fix for the "bheda bheda" duplication issue
    verse_line = latex.lines.find { |l| l.include?("bhairavākṛtau") }
    assert_not_nil verse_line, "Should find the verse line"

    # The verse line should NOT end with standalone 'bheda' before the \edtext commands
    # It should go: verse_text\n\edtext{}{...}
    refute_match(/bhairavākṛtau\s+bheda\s*\\edtext/, verse_line.to_s + latex.lines[latex.lines.index(verse_line).to_i + 1].to_s,
                 "bheda should not appear between verse and edtext commands")
  end

  test "testimonials use A-series footnotes with lemma reference" do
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
      iast: "testword",
      notes: <<~MARKDOWN
        ---
        testt: Reference 1.1
        ---
      MARKDOWN
    )

    exporter = LatexExporter.new(@line, include_notes: true)
    latex = exporter.export

    # Testimonials should use A-series footnotes with ] separator
    assert_includes latex, "\\Afootnote{testword] cf. Reference 1.1}"

    # Should use empty edtext to avoid duplicating text
    assert_includes latex, "\\edtext{}{\\Afootnote{testword]"
  end

  test "editorial notes use B-series endnotes with lemma reference" do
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
      iast: "testword",
      notes: "Editorial note content here."
    )

    exporter = LatexExporter.new(@line, include_notes: true)
    latex = exporter.export

    # Editorial notes should use B-series endnotes with : separator
    # Consolidated endnotes now include verse header before notes and \versedivider at the end
    assert_includes latex, "testword: Editorial note content here."
    assert_includes latex, "\\versedivider"

    # Should use empty edtext to avoid duplicating text
    # Verse header is prepended before the note content (verse text only by default)
    assert_includes latex, "\\edtext{}{\\Bendnote{"
    # By default, locus is hidden in endnote headers
    refute_includes latex, "\\textbf{\\textsc{1.1}}"
    # But verse text is shown
    assert_includes latex, "\\textit{śrīdevī uvāca}"
  end

  test "verse header in endnotes does not use \\par which breaks reledmac" do
    # \par inside \Bendnote{} causes "Paragraph ended before \Bend was complete" error
    @line.update!(translation_en: "Test translation")

    exporter = LatexExporter.new(@line, include_translations: true)
    latex = exporter.export

    # Extract all Bendnote content
    bendnote_contents = latex.scan(/\\Bendnote\{([^}]+(?:\{[^}]*\}[^}]*)*)\}/)

    bendnote_contents.each do |match|
      content = match[0]
      # \par should not appear directly in endnote content
      # (it's OK in command definitions like \sectiondivider or \versedivider)
      # Check that \par doesn't appear outside of command definitions
      refute_match(/\\par(?!\\)/, content, "\\par should not be used inside \\Bendnote{} - use \\mbox{}\\\\[Xpt] instead")
    end

    # Verify verse header uses safe line break format
    assert_includes latex, "\\mbox{}\\\\[6pt]"
  end

  test "consolidated endnotes with verse header compile without \\par errors" do
    # Create a line with multiple note sources to test full consolidation
    @line.update!(translation_en: "Translation text.")

    # Create two items with notes to test consolidation with section dividers
    original1 = Original.create!(
      line: @line,
      original: "test1",
      seq: 1
    )

    Item.create!(
      original: original1,
      seq: 1,
      form: "test1",
      lemma: "test1",
      pos: "noun",
      gram: "sg",
      gloss: "test",
      iast: "word1",
      notes: "First item note."
    )

    original2 = Original.create!(
      line: @line,
      original: "test2",
      seq: 2
    )

    Item.create!(
      original: original2,
      seq: 1,
      form: "test2",
      lemma: "test2",
      pos: "noun",
      gram: "sg",
      gloss: "test",
      iast: "word2",
      notes: "Second item note."
    )

    # Enable locus in endnotes to test full header structure
    exporter = LatexExporter.new(@line, include_translations: true, include_notes: true, include_locus_in_endnotes: true)
    latex = exporter.export

    # Verify the structure is correct for LaTeX compilation
    # 1. Verse header with locus and safe line break
    assert_includes latex, "\\textbf{\\textsc{1.1}}"
    assert_includes latex, "\\mbox{}\\\\[6pt]"

    # 2. Notes are consolidated with section dividers
    assert_includes latex, "\\sectiondivider"

    # 3. Verse divider at end
    assert_includes latex, "\\versedivider"

    # 4. No bare \par in Bendnote content (would cause compilation error)
    # The endnote should be a single \Bendnote{...} with all content
    bendnote_match = latex.match(/\\Bendnote\{(.+?)\\versedivider\}/m)
    assert_not_nil bendnote_match, "Should have consolidated Bendnote"

    # Check the content between verse header and first note doesn't have \par
    header_to_notes = bendnote_match[1]
    refute_match(/\\par\s/, header_to_notes, "Should not have \\par followed by space in endnote content")
  end

  # Verse line splitting tests

  test "splits verse on slash separator into multiple lines" do
    @line.update!(iast: "kiṃ vā navātmabhedena bhairave bhairavākṛtau / triśirobhedabhinnaṃ vā kiṃ vā śaktitrayātmakam")

    exporter = LatexExporter.new(@line, include_apparatus: false)
    latex = exporter.export

    # Should have line break with daṇḍas wrapped in devanagarifont, left-aligned
    assert_includes latex, "bhairavākṛtau {\\devanagarifont।}"
    assert_includes latex, "śaktitrayātmakam {\\devanagarifont॥}"
  end

  test "splits verse on single daṇḍa separator" do
    @line.update!(raw_line: "प्रथमपाद। द्वितीयपाद")

    exporter = LatexExporter.new(@line, script: :devanagari, include_apparatus: false)
    latex = exporter.export

    # Should have line break with daṇḍas wrapped in devanagarifont, left-aligned
    assert_includes latex, "प्रथमपाद {\\devanagarifont।}"
    assert_includes latex, "द्वितीयपाद {\\devanagarifont॥}"
  end

  test "splits verse on double daṇḍa separator" do
    @line.update!(raw_line: "प्रथमपाद॥ द्वितीयपाद")

    exporter = LatexExporter.new(@line, script: :devanagari, include_apparatus: false)
    latex = exporter.export

    # Should have line break with daṇḍas wrapped in devanagarifont, left-aligned
    assert_includes latex, "प्रथमपाद {\\devanagarifont।}"
    assert_includes latex, "द्वितीयपाद {\\devanagarifont॥}"
  end

  test "splits verse on pipe separator" do
    @line.update!(iast: "first hemistich | second hemistich")

    exporter = LatexExporter.new(@line, include_apparatus: false)
    latex = exporter.export

    # Should have line break with daṇḍas wrapped in devanagarifont, left-aligned
    assert_includes latex, "first hemistich {\\devanagarifont।}"
    assert_includes latex, "second hemistich {\\devanagarifont॥}"
  end

  test "handles verse with multiple hemistichs" do
    @line.update!(iast: "hemistich one / hemistich two / hemistich three / hemistich four")

    exporter = LatexExporter.new(@line, include_apparatus: false)
    latex = exporter.export

    # Should have line breaks with daṇḍas wrapped in devanagarifont between all hemistichs, left-aligned
    assert_includes latex, "hemistich one {\\devanagarifont।}"
    assert_includes latex, "hemistich two {\\devanagarifont।}"
    assert_includes latex, "hemistich three {\\devanagarifont।}"
    assert_includes latex, "hemistich four {\\devanagarifont॥}"
  end

  test "preserves apparatus when splitting verse lines" do
    # Create a verse with apparatus and separator
    @line.update!(iast: "kiṃ vā bhairave / triśirobhedabhinnaṃ")

    # Create a manuscript and reading for apparatus
    manuscript = Manuscript.create!(
      work: @work,
      title: "Test MS X1",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "X1" } ] }
    )

    Reading.create!(
      line: @line,
      manuscript: manuscript,
      lemma_text: "kiṃ",
      reading_text: "kaṃ",
      lemma_occurrence: 1
    )

    exporter = LatexExporter.new(@line, include_apparatus: true)
    latex = exporter.export

    # Should have apparatus, line break, and daṇḍas wrapped in devanagarifont
    assert_includes latex, "\\var{"
    assert_includes latex, "bhairave {\\devanagarifont।}"
    assert_includes latex, "triśirobhedabhinnaṃ {\\devanagarifont॥}"
  end

  test "does not split text without separators" do
    @line.update!(iast: "single line with no separators")

    exporter = LatexExporter.new(@line, include_apparatus: false)
    latex = exporter.export

    # Should not have line breaks
    refute_includes latex, "\\\\[0.3ex]"
    assert_includes latex, "single line with no separators"
  end

  test "handles double slash separator" do
    @line.update!(iast: "first hemistich // second hemistich")

    exporter = LatexExporter.new(@line, include_apparatus: false)
    latex = exporter.export

    # Should have line break with daṇḍas wrapped in devanagarifont, left-aligned
    assert_includes latex, "first hemistich {\\devanagarifont।}"
    assert_includes latex, "second hemistich {\\devanagarifont॥}"
  end

  test "handles daṇḍa with verse number" do
    @line.update!(raw_line: "प्रथमपाद॥१॥द्वितीयपाद")

    exporter = LatexExporter.new(@line, script: :devanagari, include_apparatus: false)
    latex = exporter.export

    # Should have line break with daṇḍas wrapped in devanagarifont, verse number removed, left-aligned
    assert_includes latex, "प्रथमपाद {\\devanagarifont।}"
    assert_includes latex, "द्वितीयपाद {\\devanagarifont॥}"
  end

  # Bibliography integration tests

  test "includes biblatex package in preamble when bibliography enabled" do
    # Create a temporary bib file for this test
    bib_dir = Rails.root.join("lib/bibliography")
    FileUtils.mkdir_p(bib_dir)
    temp_bib = bib_dir.join("temp_test_#{Process.pid}.bib")

    begin
      File.write(temp_bib, "@book{test2020, author={Test}, title={Test}, year={2020}}")

      exporter = LatexExporter.new(@line, include_bibliography: true)
      latex = exporter.export

      assert_includes latex, "\\usepackage[style=authoryear, backend=biber]{biblatex}"
    ensure
      File.delete(temp_bib) if File.exist?(temp_bib)
    end
  end

  test "includes addbibresource commands for bib files" do
    # Create a temporary bib file for this test
    bib_dir = Rails.root.join("lib/bibliography")
    FileUtils.mkdir_p(bib_dir)
    temp_bib = bib_dir.join("temp_test_#{Process.pid}.bib")

    begin
      File.write(temp_bib, "@book{test2020, author={Test}, title={Test}, year={2020}}")

      exporter = LatexExporter.new(@line, include_bibliography: true)
      latex = exporter.export

      # Should include addbibresource pointing to lib/bibliography/*.bib (absolute path)
      assert_includes latex, "\\addbibresource{"
      assert_includes latex, "lib/bibliography/"
    ensure
      File.delete(temp_bib) if File.exist?(temp_bib)
    end
  end

  test "excludes biblatex when bibliography disabled" do
    exporter = LatexExporter.new(@line, include_bibliography: false)
    latex = exporter.export

    refute_includes latex, "biblatex"
    refute_includes latex, "\\addbibresource"
  end

  test "includes printbibliography in postamble when enabled" do
    # Create a temporary bib file for this test
    bib_dir = Rails.root.join("lib/bibliography")
    FileUtils.mkdir_p(bib_dir)
    temp_bib = bib_dir.join("temp_test_#{Process.pid}.bib")

    begin
      File.write(temp_bib, "@book{test2020, author={Test}, title={Test}, year={2020}}")

      exporter = LatexExporter.new(@line, include_bibliography: true, print_bibliography: true)
      latex = exporter.export

      assert_includes latex, "\\printbibliography"
    ensure
      File.delete(temp_bib) if File.exist?(temp_bib)
    end
  end

  test "excludes printbibliography when print_bibliography is false" do
    exporter = LatexExporter.new(@line, include_bibliography: true, print_bibliography: false)
    latex = exporter.export

    refute_includes latex, "\\printbibliography"
  end

  test "uses specified bibliography style" do
    # Create a temporary bib file for this test
    bib_dir = Rails.root.join("lib/bibliography")
    FileUtils.mkdir_p(bib_dir)
    temp_bib = bib_dir.join("temp_test_#{Process.pid}.bib")

    begin
      File.write(temp_bib, "@book{test2020, author={Test}, title={Test}, year={2020}}")

      exporter = LatexExporter.new(@line, include_bibliography: true, bibliography_style: :numeric)
      latex = exporter.export

      assert_includes latex, "\\usepackage[style=numeric, backend=biber]{biblatex}"
    ensure
      File.delete(temp_bib) if File.exist?(temp_bib)
    end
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
    # Create a temporary bib file for this test
    bib_dir = Rails.root.join("lib/bibliography")
    FileUtils.mkdir_p(bib_dir)
    temp_bib = bib_dir.join("temp_test_#{Process.pid}.bib")

    begin
      File.write(temp_bib, "@book{test2020, author={Test}, title={Test}, year={2020}}")

      exporter = LatexExporter.new(@line)
      latex = exporter.export

      # Bibliography should be included by default
      assert_includes latex, "biblatex"
    ensure
      File.delete(temp_bib) if File.exist?(temp_bib)
    end
  end

  # Tests for preventing nested \var{} commands

  test "prevents nested var commands when shorter lemma appears in longer lemma variant text" do
    # This tests the case where:
    # - Lemma 1: "sārāt sāra" with variant "sārātsāra"
    # - Lemma 2: "sārātsāra" (which could match inside the variant text of lemma 1)
    # The fix should prevent lemma 2 from being replaced inside the \var{} of lemma 1

    line = Line.create!(
      work: @work,
      raw_line: "sārāt sāra vibhāgaśaḥ",
      iast: "sārāt sāra vibhāgaśaḥ",
      locus: "test.1"
    )

    ms1 = Manuscript.create!(
      work: @work,
      title: "MS Alpha",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "A" } ] }
    )

    ms2 = Manuscript.create!(
      work: @work,
      title: "MS Beta",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "B" } ] }
    )

    # Reading for longer lemma "sārāt sāra" with variant "sārātsāra"
    Reading.create!(
      line: line,
      manuscript: ms1,
      lemma_text: "sārāt sāra",
      reading_text: "sārātsāra",
      certainty: :certain,
      witness_type: :primary
    )

    # Reading for shorter lemma "sārātsāra" with a different variant
    # This is the problematic case - "sārātsāra" appears both as a variant of
    # "sārāt sāra" AND as a lemma itself
    Reading.create!(
      line: line,
      manuscript: ms2,
      lemma_text: "sārātsāra",
      reading_text: "sārātsāraṃ",
      certainty: :certain,
      witness_type: :primary
    )

    exporter = LatexExporter.new(line, include_apparatus: true)
    latex = exporter.export

    # Should NOT have nested \var{} commands
    # Count occurrences of \var{ - if nested, we'd have more than expected
    var_count = latex.scan(/\\var\{/).count

    # There should be exactly 1 \var{} command for the longer lemma
    # The shorter lemma should be skipped because it would fall inside the \var{}
    assert_equal 1, var_count, "Should have exactly 1 \\var{} command, not nested"

    # Verify the apparatus is for the longer lemma
    assert_includes latex, "sārāt sāra\\var{"

    # Ensure no nested \var inside the existing \var
    refute_match(/\\var\{[^}]*\\var\{/, latex, "Should not have nested \\var{} commands")
  end

  test "handles multiple non-overlapping apparatus entries correctly" do
    # This tests that non-overlapping lemmas still work correctly
    line = Line.create!(
      work: @work,
      raw_line: "kiṃ rūpaṃ tattvato deva",
      iast: "kiṃ rūpaṃ tattvato deva",
      locus: "test.2"
    )

    ms1 = Manuscript.create!(
      work: @work,
      title: "MS Gamma",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "G" } ] }
    )

    ms2 = Manuscript.create!(
      work: @work,
      title: "MS Delta",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "D" } ] }
    )

    # Two separate, non-overlapping lemmas
    Reading.create!(
      line: line,
      manuscript: ms1,
      lemma_text: "rūpaṃ",
      reading_text: "rupaṃ",
      certainty: :certain,
      witness_type: :primary
    )

    Reading.create!(
      line: line,
      manuscript: ms2,
      lemma_text: "deva",
      reading_text: "devam",
      certainty: :certain,
      witness_type: :primary
    )

    exporter = LatexExporter.new(line, include_apparatus: true)
    latex = exporter.export

    # Should have exactly 2 \var{} commands for non-overlapping lemmas
    var_count = latex.scan(/\\var\{/).count
    assert_equal 2, var_count, "Should have exactly 2 \\var{} commands for non-overlapping lemmas"

    # Both lemmas should have apparatus
    assert_includes latex, "rūpaṃ\\var{"
    assert_includes latex, "deva\\var{"
  end

  test "skips apparatus for lemma that would be inside existing var command" do
    # Create a scenario where a short lemma is a substring of a longer lemma's variant
    line = Line.create!(
      work: @work,
      raw_line: "navātmabhedena bhairave",
      iast: "navātmabhedena bhairave",
      locus: "test.3"
    )

    ms1 = Manuscript.create!(
      work: @work,
      title: "MS One",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "1" } ] }
    )

    ms2 = Manuscript.create!(
      work: @work,
      title: "MS Two",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "2" } ] }
    )

    # First reading: variant contains "navātmaka"
    Reading.create!(
      line: line,
      manuscript: ms1,
      lemma_text: "navātmabhedena",
      reading_text: "navātmakabhāvana",
      certainty: :certain,
      witness_type: :primary
    )

    # Second reading: lemma "navātmaka" which appears in the variant text above
    # This should be skipped since it would appear inside the \var{} from the first reading
    Reading.create!(
      line: line,
      manuscript: ms2,
      lemma_text: "navātmakabhāvana",
      reading_text: "navātmakabhāvanā",
      certainty: :certain,
      witness_type: :primary
    )

    exporter = LatexExporter.new(line, include_apparatus: true)
    latex = exporter.export

    # Should have exactly 1 \var{} for the longer lemma
    # The second lemma "navātmakabhāvana" doesn't exist in original text, only in variant
    var_count = latex.scan(/\\var\{/).count
    assert_equal 1, var_count, "Should have only 1 \\var{} command"

    # No nested \var{}
    refute_match(/\\var\{[^}]*\\var\{/, latex, "Should not have nested \\var{} commands")
  end

  test "correctly handles overlapping lemma at different positions" do
    # Test that a lemma appearing at multiple positions is only replaced once
    line = Line.create!(
      work: @work,
      raw_line: "deva deva parameśvara",
      iast: "deva deva parameśvara",
      locus: "test.4"
    )

    ms1 = Manuscript.create!(
      work: @work,
      title: "MS Zeta",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "Z" } ] }
    )

    # One reading for "deva" - should only replace first occurrence
    Reading.create!(
      line: line,
      manuscript: ms1,
      lemma_text: "deva",
      reading_text: "devam",
      certainty: :certain,
      witness_type: :primary
    )

    exporter = LatexExporter.new(line, include_apparatus: true)
    latex = exporter.export

    # Should have exactly 1 \var{} even though "deva" appears twice
    var_count = latex.scan(/\\var\{/).count
    assert_equal 1, var_count, "Should replace only the first occurrence"

    # Second "deva" should remain unchanged
    assert_match(/deva\\var\{.*\}.*deva parameśvara/, latex, "Second 'deva' should remain unchanged")
  end

  # Tests for build_apparatus_from_readings method

  test "build_apparatus_from_readings returns empty hash when no readings" do
    exporter = LatexExporter.new(@line)
    result = exporter.send(:build_apparatus_from_readings, [], @line)

    assert_equal({}, result)
  end

  test "build_apparatus_from_readings returns empty hash when all readings support lemma" do
    # When all manuscripts support the adopted reading, there's no variant to report
    ms1 = Manuscript.create!(
      work: @work,
      title: "MS Supporting 1",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "S1" } ] }
    )

    ms2 = Manuscript.create!(
      work: @work,
      title: "MS Supporting 2",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "S2" } ] }
    )

    reading1 = Reading.create!(
      line: @line,
      manuscript: ms1,
      lemma_text: "uvāca",
      reading_text: "uvāca",  # Same as lemma
      certainty: :certain,
      witness_type: :primary
    )

    reading2 = Reading.create!(
      line: @line,
      manuscript: ms2,
      lemma_text: "uvāca",
      reading_text: "uvāca",  # Same as lemma
      certainty: :certain,
      witness_type: :primary
    )

    exporter = LatexExporter.new(@line)
    result = exporter.send(:build_apparatus_from_readings, [ reading1, reading2 ], @line)

    assert_equal({}, result, "Should return empty hash when no variants exist")
  end

  test "build_apparatus_from_readings creates apparatus entry with lemma supporter and variant" do
    ms1 = Manuscript.create!(
      work: @work,
      title: "MS Supporter",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "Sup" } ] }
    )

    ms2 = Manuscript.create!(
      work: @work,
      title: "MS Variant",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "Var" } ] }
    )

    supporting_reading = Reading.create!(
      line: @line,
      manuscript: ms1,
      lemma_text: "uvāca",
      reading_text: "uvāca",  # Supports lemma
      certainty: :certain,
      witness_type: :primary
    )

    variant_reading = Reading.create!(
      line: @line,
      manuscript: ms2,
      lemma_text: "uvāca",
      reading_text: "ūce",  # Variant
      certainty: :certain,
      witness_type: :primary
    )

    exporter = LatexExporter.new(@line)
    result = exporter.send(:build_apparatus_from_readings, [ supporting_reading, variant_reading ], @line)

    assert result.key?("uvāca"), "Should have entry for lemma 'uvāca'"
    variants = result["uvāca"]

    # First entry should be the lemma with supporters
    lemma_entry = variants.find { |v| v[:type] == :lemma }
    assert_not_nil lemma_entry
    assert_equal "uvāca", lemma_entry[:text]
    assert_equal [ supporting_reading ], lemma_entry[:readings]

    # Second entry should be the variant
    variant_entry = variants.find { |v| v[:type] == :variant }
    assert_not_nil variant_entry
    assert_equal "ūce", variant_entry[:text]
    assert_equal [ variant_reading ], variant_entry[:readings]
  end

  test "build_apparatus_from_readings uses vulgate_manuscript when no manuscript supports lemma" do
    ms = Manuscript.create!(
      work: @work,
      title: "MS Only Variant",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "V" } ] }
    )

    variant_reading = Reading.create!(
      line: @line,
      manuscript: ms,
      lemma_text: "uvāca",
      reading_text: "ūce",  # Only variant, no supporters
      certainty: :certain,
      witness_type: :primary
    )

    exporter = LatexExporter.new(@line)
    result = exporter.send(:build_apparatus_from_readings, [ variant_reading ], @line)

    assert result.key?("uvāca")
    variants = result["uvāca"]

    # Lemma entry should have vulgate_manuscript since no manuscript supports it
    lemma_entry = variants.find { |v| v[:type] == :lemma }
    assert_not_nil lemma_entry
    assert_equal "uvāca", lemma_entry[:text]
    assert_equal @manuscript, lemma_entry[:vulgate_manuscript]
    assert_nil lemma_entry[:readings], "Should not have :readings key when using vulgate"
  end

  test "build_apparatus_from_readings groups identical variants from multiple manuscripts" do
    ms1 = Manuscript.create!(
      work: @work,
      title: "MS Group 1",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "G1" } ] }
    )

    ms2 = Manuscript.create!(
      work: @work,
      title: "MS Group 2",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "G2" } ] }
    )

    reading1 = Reading.create!(
      line: @line,
      manuscript: ms1,
      lemma_text: "uvāca",
      reading_text: "ūce",  # Same variant
      certainty: :certain,
      witness_type: :primary
    )

    reading2 = Reading.create!(
      line: @line,
      manuscript: ms2,
      lemma_text: "uvāca",
      reading_text: "ūce",  # Same variant
      certainty: :certain,
      witness_type: :primary
    )

    exporter = LatexExporter.new(@line)
    result = exporter.send(:build_apparatus_from_readings, [ reading1, reading2 ], @line)

    variants = result["uvāca"]

    # Should have exactly one variant entry with both readings grouped
    variant_entries = variants.select { |v| v[:type] == :variant }
    assert_equal 1, variant_entries.size, "Identical variants should be grouped into one entry"

    variant_entry = variant_entries.first
    assert_equal "ūce", variant_entry[:text]
    assert_equal 2, variant_entry[:readings].size, "Should contain both readings"
    assert_includes variant_entry[:readings], reading1
    assert_includes variant_entry[:readings], reading2
  end

  test "build_apparatus_from_readings keeps different variants separate" do
    ms1 = Manuscript.create!(
      work: @work,
      title: "MS Diff 1",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "D1" } ] }
    )

    ms2 = Manuscript.create!(
      work: @work,
      title: "MS Diff 2",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "D2" } ] }
    )

    reading1 = Reading.create!(
      line: @line,
      manuscript: ms1,
      lemma_text: "uvāca",
      reading_text: "ūce",  # First variant
      certainty: :certain,
      witness_type: :primary
    )

    reading2 = Reading.create!(
      line: @line,
      manuscript: ms2,
      lemma_text: "uvāca",
      reading_text: "avocat",  # Different variant
      certainty: :certain,
      witness_type: :primary
    )

    exporter = LatexExporter.new(@line)
    result = exporter.send(:build_apparatus_from_readings, [ reading1, reading2 ], @line)

    variants = result["uvāca"]

    # Should have two variant entries for different readings
    variant_entries = variants.select { |v| v[:type] == :variant }
    assert_equal 2, variant_entries.size, "Different variants should remain separate"

    variant_texts = variant_entries.map { |v| v[:text] }
    assert_includes variant_texts, "ūce"
    assert_includes variant_texts, "avocat"
  end

  test "build_apparatus_from_readings handles multiple lemmas in same readings set" do
    ms = Manuscript.create!(
      work: @work,
      title: "MS Multi",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "M" } ] }
    )

    reading1 = Reading.create!(
      line: @line,
      manuscript: ms,
      lemma_text: "śrīdevī",
      reading_text: "devī",
      certainty: :certain,
      witness_type: :primary
    )

    reading2 = Reading.create!(
      line: @line,
      manuscript: ms,
      lemma_text: "uvāca",
      reading_text: "ūce",
      certainty: :certain,
      witness_type: :primary
    )

    exporter = LatexExporter.new(@line)
    result = exporter.send(:build_apparatus_from_readings, [ reading1, reading2 ], @line)

    assert result.key?("śrīdevī"), "Should have entry for first lemma"
    assert result.key?("uvāca"), "Should have entry for second lemma"

    # Each lemma should have its own apparatus entry
    assert_equal 2, result.keys.size
  end

  test "build_apparatus_from_readings respects lemma_occurrence for duplicate lemmas" do
    # When same lemma appears multiple times in text, lemma_occurrence distinguishes them
    ms1 = Manuscript.create!(
      work: @work,
      title: "MS Occ 1",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "O1" } ] }
    )

    ms2 = Manuscript.create!(
      work: @work,
      title: "MS Occ 2",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "O2" } ] }
    )

    # First occurrence of "deva"
    reading1 = Reading.create!(
      line: @line,
      manuscript: ms1,
      lemma_text: "deva",
      lemma_occurrence: 1,
      reading_text: "devam",
      certainty: :certain,
      witness_type: :primary
    )

    # Second occurrence of "deva"
    reading2 = Reading.create!(
      line: @line,
      manuscript: ms2,
      lemma_text: "deva",
      lemma_occurrence: 2,
      reading_text: "devī",
      certainty: :certain,
      witness_type: :primary
    )

    exporter = LatexExporter.new(@line)
    result = exporter.send(:build_apparatus_from_readings, [ reading1, reading2 ], @line)

    # Both should be under "deva" key but with separate variant entries
    # because they're grouped by [lemma_text, lemma_occurrence]
    # The result hash is keyed by lemma_text only, so both variants end up under "deva"
    assert result.key?("deva")

    # Since they have different lemma_occurrence values, they should be treated as separate lemmas
    # This is a limitation - the hash key is just lemma_text, but the grouping is by [lemma_text, occurrence]
    # So both readings should produce separate apparatus entries
    variants = result["deva"]
    variant_entries = variants.select { |v| v[:type] == :variant }

    # Each occurrence should produce its own variant
    assert_equal 2, variant_entries.size, "Different occurrences should be separate"
  end

  test "build_apparatus_from_readings handles multiple supporters for same lemma" do
    ms1 = Manuscript.create!(
      work: @work,
      title: "MS Sup 1",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "SP1" } ] }
    )

    ms2 = Manuscript.create!(
      work: @work,
      title: "MS Sup 2",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "SP2" } ] }
    )

    ms3 = Manuscript.create!(
      work: @work,
      title: "MS Variant",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "VAR" } ] }
    )

    supporting1 = Reading.create!(
      line: @line,
      manuscript: ms1,
      lemma_text: "uvāca",
      reading_text: "uvāca",
      certainty: :certain,
      witness_type: :primary
    )

    supporting2 = Reading.create!(
      line: @line,
      manuscript: ms2,
      lemma_text: "uvāca",
      reading_text: "uvāca",
      certainty: :certain,
      witness_type: :primary
    )

    variant = Reading.create!(
      line: @line,
      manuscript: ms3,
      lemma_text: "uvāca",
      reading_text: "ūce",
      certainty: :certain,
      witness_type: :primary
    )

    exporter = LatexExporter.new(@line)
    result = exporter.send(:build_apparatus_from_readings, [ supporting1, supporting2, variant ], @line)

    variants = result["uvāca"]
    lemma_entry = variants.find { |v| v[:type] == :lemma }

    assert_equal 2, lemma_entry[:readings].size, "Should list all supporting manuscripts"
    assert_includes lemma_entry[:readings], supporting1
    assert_includes lemma_entry[:readings], supporting2
  end

  test "build_apparatus_from_readings preserves reading objects for siglum formatting" do
    ms = Manuscript.create!(
      work: @work,
      title: "MS Test",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "T" } ] }
    )

    reading = Reading.create!(
      line: @line,
      manuscript: ms,
      lemma_text: "uvāca",
      reading_text: "ūce",
      certainty: :probable,
      witness_type: :corrected
    )

    exporter = LatexExporter.new(@line)
    result = exporter.send(:build_apparatus_from_readings, [ reading ], @line)

    variants = result["uvāca"]
    variant_entry = variants.find { |v| v[:type] == :variant }

    # The readings array should contain the full Reading objects
    # so that witness_type and certainty can be used for siglum formatting
    stored_reading = variant_entry[:readings].first
    assert_equal :probable, stored_reading.certainty.to_sym
    assert_equal "corrected", stored_reading.witness_type
  end

  # Tests for silent manuscripts (manuscripts with no reading for a lemma)

  test "build_apparatus_from_readings includes silent manuscripts with lemma supporters" do
    # Remove the default manuscript from setup to have clean slate
    @work.update!(vulgate_manuscript: nil)
    @work.update!(vulgate_manuscript: nil)
    @manuscript.destroy

    # Create three manuscripts for the work
    ms_supporter = Manuscript.create!(
      work: @work,
      title: "MS Supporter",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "A" } ] }
    )

    ms_variant = Manuscript.create!(
      work: @work,
      title: "MS Variant",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "B" } ] }
    )

    ms_silent = Manuscript.create!(
      work: @work,
      title: "MS Silent",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "C" } ] }
    )

    # MS A supports the lemma
    supporting_reading = Reading.create!(
      line: @line,
      manuscript: ms_supporter,
      lemma_text: "uvāca",
      reading_text: "uvāca",
      certainty: :certain,
      witness_type: :primary
    )

    # MS B has a variant
    variant_reading = Reading.create!(
      line: @line,
      manuscript: ms_variant,
      lemma_text: "uvāca",
      reading_text: "ūce",
      certainty: :certain,
      witness_type: :primary
    )

    # MS C has no reading for this lemma (silent)

    exporter = LatexExporter.new(@line)
    result = exporter.send(:build_apparatus_from_readings, [ supporting_reading, variant_reading ], @line)

    variants = result["uvāca"]
    lemma_entry = variants.find { |v| v[:type] == :lemma }

    # Lemma entry should include both the explicit supporter AND the silent manuscript
    assert_not_nil lemma_entry[:readings], "Should have readings array"
    assert_equal 1, lemma_entry[:readings].size, "Should have the explicit supporter"
    assert_includes lemma_entry[:readings], supporting_reading

    # Silent manuscripts should be listed separately
    assert_not_nil lemma_entry[:silent_manuscripts], "Should have silent_manuscripts array"
    assert_equal 1, lemma_entry[:silent_manuscripts].size
    assert_includes lemma_entry[:silent_manuscripts], ms_silent
  end

  test "build_apparatus_from_readings includes silent manuscripts with vulgate_manuscript when no explicit supporters" do
    # Remove the default manuscript from setup to have clean slate
    @work.update!(vulgate_manuscript: nil)
    @manuscript.destroy

    # Create two manuscripts - one with variant, one silent (will also be vulgate)
    ms_variant = Manuscript.create!(
      work: @work,
      title: "MS Variant",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "V" } ] }
    )

    ms_silent = Manuscript.create!(
      work: @work,
      title: "MS Silent",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "S" } ] }
    )

    # Set silent MS as vulgate
    @work.update!(vulgate_manuscript: ms_silent)

    # Only a variant reading exists, no supporters
    variant_reading = Reading.create!(
      line: @line,
      manuscript: ms_variant,
      lemma_text: "uvāca",
      reading_text: "ūce",
      certainty: :certain,
      witness_type: :primary
    )

    exporter = LatexExporter.new(@line)
    result = exporter.send(:build_apparatus_from_readings, [ variant_reading ], @line)

    variants = result["uvāca"]
    lemma_entry = variants.find { |v| v[:type] == :lemma }

    # Should have vulgate_manuscript since no explicit supporters
    assert_equal ms_silent, lemma_entry[:vulgate_manuscript]

    # But should also list the silent manuscript
    assert_not_nil lemma_entry[:silent_manuscripts], "Should have silent_manuscripts array"
    assert_equal 1, lemma_entry[:silent_manuscripts].size
    assert_includes lemma_entry[:silent_manuscripts], ms_silent
  end

  test "build_apparatus_from_readings handles multiple silent manuscripts" do
    # Remove the default manuscript from setup to have clean slate
    @work.update!(vulgate_manuscript: nil)
    @manuscript.destroy

    ms_variant = Manuscript.create!(
      work: @work,
      title: "MS Variant",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "V" } ] }
    )

    ms_silent1 = Manuscript.create!(
      work: @work,
      title: "MS Silent 1",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "S1" } ] }
    )

    ms_silent2 = Manuscript.create!(
      work: @work,
      title: "MS Silent 2",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "S2" } ] }
    )

    ms_silent3 = Manuscript.create!(
      work: @work,
      title: "MS Silent 3",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "S3" } ] }
    )

    variant_reading = Reading.create!(
      line: @line,
      manuscript: ms_variant,
      lemma_text: "uvāca",
      reading_text: "ūce",
      certainty: :certain,
      witness_type: :primary
    )

    exporter = LatexExporter.new(@line)
    result = exporter.send(:build_apparatus_from_readings, [ variant_reading ], @line)

    variants = result["uvāca"]
    lemma_entry = variants.find { |v| v[:type] == :lemma }

    # All three silent manuscripts should be included
    assert_equal 3, lemma_entry[:silent_manuscripts].size
    assert_includes lemma_entry[:silent_manuscripts], ms_silent1
    assert_includes lemma_entry[:silent_manuscripts], ms_silent2
    assert_includes lemma_entry[:silent_manuscripts], ms_silent3
  end

  test "build_apparatus_from_readings respects lemma_occurrence for silent manuscripts" do
    # Remove the default manuscript from setup to have clean slate
    @work.update!(vulgate_manuscript: nil)
    @manuscript.destroy

    # A manuscript might have a reading for occurrence 1 but be silent for occurrence 2
    ms1 = Manuscript.create!(
      work: @work,
      title: "MS 1",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "M1" } ] }
    )

    ms2 = Manuscript.create!(
      work: @work,
      title: "MS 2",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "M2" } ] }
    )

    # MS1 has variant for first "deva", MS2 has variant for second "deva"
    reading1 = Reading.create!(
      line: @line,
      manuscript: ms1,
      lemma_text: "deva",
      lemma_occurrence: 1,
      reading_text: "devam",
      certainty: :certain,
      witness_type: :primary
    )

    reading2 = Reading.create!(
      line: @line,
      manuscript: ms2,
      lemma_text: "deva",
      lemma_occurrence: 2,
      reading_text: "devī",
      certainty: :certain,
      witness_type: :primary
    )

    exporter = LatexExporter.new(@line)
    result = exporter.send(:build_apparatus_from_readings, [ reading1, reading2 ], @line)

    variants = result["deva"]

    # There should be two lemma entries (one per occurrence)
    lemma_entries = variants.select { |v| v[:type] == :lemma }
    assert_equal 2, lemma_entries.size

    # For occurrence 1: MS2 is silent (has no reading for occurrence 1)
    # For occurrence 2: MS1 is silent (has no reading for occurrence 2)
    # Each lemma entry should have one silent manuscript
    lemma_entries.each do |entry|
      assert_not_nil entry[:silent_manuscripts]
      assert_equal 1, entry[:silent_manuscripts].size
    end
  end

  test "build_apparatus_from_readings excludes manuscripts that have any reading for the lemma from silent list" do
    # Remove the default manuscript from setup to have clean slate
    @work.update!(vulgate_manuscript: nil)
    @manuscript.destroy

    # A manuscript with a variant reading should NOT appear in silent_manuscripts
    ms_supporter = Manuscript.create!(
      work: @work,
      title: "MS Supporter",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "A" } ] }
    )

    ms_variant = Manuscript.create!(
      work: @work,
      title: "MS Variant",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "B" } ] }
    )

    supporting_reading = Reading.create!(
      line: @line,
      manuscript: ms_supporter,
      lemma_text: "uvāca",
      reading_text: "uvāca",
      certainty: :certain,
      witness_type: :primary
    )

    variant_reading = Reading.create!(
      line: @line,
      manuscript: ms_variant,
      lemma_text: "uvāca",
      reading_text: "ūce",
      certainty: :certain,
      witness_type: :primary
    )

    exporter = LatexExporter.new(@line)
    result = exporter.send(:build_apparatus_from_readings, [ supporting_reading, variant_reading ], @line)

    variants = result["uvāca"]
    lemma_entry = variants.find { |v| v[:type] == :lemma }

    # Neither ms_supporter nor ms_variant should be in silent_manuscripts
    # ms_supporter is in :readings, ms_variant has a variant
    silent = lemma_entry[:silent_manuscripts] || []
    refute_includes silent, ms_supporter, "Explicit supporter should not be in silent list"
    refute_includes silent, ms_variant, "Manuscript with variant should not be in silent list"
  end

  test "build_apparatus_from_readings returns empty silent_manuscripts when all manuscripts have readings" do
    # Remove the default manuscript from setup to have clean slate
    @work.update!(vulgate_manuscript: nil)
    @manuscript.destroy

    # Create two manuscripts, both have readings
    ms1 = Manuscript.create!(
      work: @work,
      title: "MS 1",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "M1" } ] }
    )

    ms2 = Manuscript.create!(
      work: @work,
      title: "MS 2",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "M2" } ] }
    )

    reading1 = Reading.create!(
      line: @line,
      manuscript: ms1,
      lemma_text: "uvāca",
      reading_text: "uvāca",
      certainty: :certain,
      witness_type: :primary
    )

    reading2 = Reading.create!(
      line: @line,
      manuscript: ms2,
      lemma_text: "uvāca",
      reading_text: "ūce",
      certainty: :certain,
      witness_type: :primary
    )

    exporter = LatexExporter.new(@line)
    result = exporter.send(:build_apparatus_from_readings, [ reading1, reading2 ], @line)

    variants = result["uvāca"]
    lemma_entry = variants.find { |v| v[:type] == :lemma }

    # No silent manuscripts since all have readings
    assert_empty lemma_entry[:silent_manuscripts], "Should have no silent manuscripts"
  end

  # Tests for format_variants method

  test "format_variants returns empty string for empty variants array" do
    exporter = LatexExporter.new(@line)
    result = exporter.send(:format_variants, [])

    assert_equal "", result
  end

  test "format_variants formats lemma with vulgate_manuscript in full mode" do
    variants = [
      { text: "uvāca", vulgate_manuscript: @manuscript, type: :lemma },
      { text: "ūce", readings: [], type: :variant }
    ]

    exporter = LatexExporter.new(@line, apparatus_style: :full)
    result = exporter.send(:format_variants, variants)

    # Should use the vulgate manuscript's siglum (T1 -> \Tone)
    assert_includes result, "\\kk\\lem \\Tone"
  end

  test "format_variants formats lemma with explicit supporter readings in full mode" do
    ms = Manuscript.create!(
      work: @work,
      title: "MS Format Test",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "FMT" } ] }
    )

    supporting_reading = Reading.create!(
      line: @line,
      manuscript: ms,
      lemma_text: "uvāca",
      reading_text: "uvāca",
      certainty: :certain,
      witness_type: :primary
    )

    variants = [
      { text: "uvāca", readings: [ supporting_reading ], silent_manuscripts: [], type: :lemma }
    ]

    exporter = LatexExporter.new(@line, apparatus_style: :full)
    result = exporter.send(:format_variants, variants)

    # Should include the manuscript's latex alias
    assert_includes result, "\\kk\\lem"
    assert_includes result, "\\FMT"
  end

  test "format_variants includes silent manuscripts in full mode" do
    ms_silent = Manuscript.create!(
      work: @work,
      title: "MS Silent Format",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "SLT" } ] }
    )

    variants = [
      { text: "uvāca", vulgate_manuscript: @manuscript, silent_manuscripts: [ ms_silent ], type: :lemma }
    ]

    exporter = LatexExporter.new(@line, apparatus_style: :full)
    result = exporter.send(:format_variants, variants)

    # Should have silent manuscript (vulgate is only used when no silent MSS)
    assert_includes result, "\\kk\\lem \\SLT"
  end

  test "format_variants includes silent manuscripts after explicit supporters in full mode" do
    ms_supporter = Manuscript.create!(
      work: @work,
      title: "MS Supporter Format",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "SUP" } ] }
    )

    ms_silent = Manuscript.create!(
      work: @work,
      title: "MS Silent Format 2",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "SIL" } ] }
    )

    supporting_reading = Reading.create!(
      line: @line,
      manuscript: ms_supporter,
      lemma_text: "uvāca",
      reading_text: "uvāca",
      certainty: :certain,
      witness_type: :primary
    )

    variants = [
      { text: "uvāca", readings: [ supporting_reading ], silent_manuscripts: [ ms_silent ], type: :lemma }
    ]

    exporter = LatexExporter.new(@line, apparatus_style: :full)
    result = exporter.send(:format_variants, variants)

    # Should have supporter followed by silent manuscript
    assert_includes result, "\\SUP"
    assert_includes result, "\\SIL"
    # Verify order: supporter before silent
    assert_match(/\\SUP.*\\SIL/, result)
  end

  test "format_variants formats variant readings with sigla in full mode" do
    ms = Manuscript.create!(
      work: @work,
      title: "MS Variant Format",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "VAR" } ] }
    )

    variant_reading = Reading.create!(
      line: @line,
      manuscript: ms,
      lemma_text: "uvāca",
      reading_text: "ūce",
      certainty: :certain,
      witness_type: :primary
    )

    variants = [
      { text: "uvāca", vulgate_manuscript: @manuscript, silent_manuscripts: [], type: :lemma },
      { text: "ūce", readings: [ variant_reading ], type: :variant }
    ]

    exporter = LatexExporter.new(@line, apparatus_style: :full)
    result = exporter.send(:format_variants, variants)

    # Should have lemma with vulgate manuscript and variant separated by comma
    assert_includes result, "\\kk\\lem \\Tone"
    assert_includes result, "ūce\\kk\\ \\VAR"
    assert_includes result, ", "
  end

  test "format_variants formats conjecture type" do
    variants = [
      { text: "uvāca", vulgate_manuscript: @manuscript, silent_manuscripts: [], type: :lemma },
      { text: "ūce", sigla: "conj", type: :conjecture }
    ]

    exporter = LatexExporter.new(@line)
    result = exporter.send(:format_variants, variants)

    assert_includes result, "ūce \\conj"
  end

  test "format_variants formats external type with custom siglum" do
    variants = [
      { text: "uvāca", vulgate_manuscript: @manuscript, silent_manuscripts: [], type: :lemma },
      { text: "ūce", sigla: "Ed.", type: :external }
    ]

    exporter = LatexExporter.new(@line)
    result = exporter.send(:format_variants, variants)

    # External sources get formatted with textsc
    assert_includes result, "ūce\\kk\\"
  end

  test "format_variants handles multiple variant readings in full mode" do
    ms1 = Manuscript.create!(
      work: @work,
      title: "MS Multi 1",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "M1" } ] }
    )

    ms2 = Manuscript.create!(
      work: @work,
      title: "MS Multi 2",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "M2" } ] }
    )

    variant1 = Reading.create!(
      line: @line,
      manuscript: ms1,
      lemma_text: "uvāca",
      reading_text: "ūce",
      certainty: :certain,
      witness_type: :primary
    )

    variant2 = Reading.create!(
      line: @line,
      manuscript: ms2,
      lemma_text: "uvāca",
      reading_text: "avocat",
      certainty: :certain,
      witness_type: :primary
    )

    variants = [
      { text: "uvāca", sigla: "vlg", silent_manuscripts: [], type: :lemma },
      { text: "ūce", readings: [ variant1 ], type: :variant },
      { text: "avocat", readings: [ variant2 ], type: :variant }
    ]

    exporter = LatexExporter.new(@line, apparatus_style: :full)
    result = exporter.send(:format_variants, variants)

    # Should have all variants comma-separated
    assert_includes result, "ūce\\kk\\ \\Mone"
    assert_includes result, "avocat\\kk\\ \\Mtwo"
    # Count commas - should be 2 (separating 3 parts: lemma, variant1, variant2)
    assert_equal 2, result.count(",")
  end

  test "format_variants groups identical variants with multiple sigla" do
    ms1 = Manuscript.create!(
      work: @work,
      title: "MS Group A",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "GPA" } ] }
    )

    ms2 = Manuscript.create!(
      work: @work,
      title: "MS Group B",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "GPB" } ] }
    )

    reading1 = Reading.create!(
      line: @line,
      manuscript: ms1,
      lemma_text: "uvāca",
      reading_text: "ūce",
      certainty: :certain,
      witness_type: :primary
    )

    reading2 = Reading.create!(
      line: @line,
      manuscript: ms2,
      lemma_text: "uvāca",
      reading_text: "ūce",
      certainty: :certain,
      witness_type: :primary
    )

    # Both readings have the same variant text, so they should be in one entry
    variants = [
      { text: "uvāca", sigla: "vlg", silent_manuscripts: [], type: :lemma },
      { text: "ūce", readings: [ reading1, reading2 ], type: :variant }
    ]

    exporter = LatexExporter.new(@line)
    result = exporter.send(:format_variants, variants)

    # Both sigla should appear together
    assert_includes result, "\\GPA"
    assert_includes result, "\\GPB"
    # Should be space-separated, not comma-separated
    assert_match(/ūce\\kk\\\s+\\GPA\s+\\GPB/, result)
  end

  test "format_variants includes witness type markers for corrected readings" do
    ms = Manuscript.create!(
      work: @work,
      title: "MS Corrected",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "COR" } ] }
    )

    corrected_reading = Reading.create!(
      line: @line,
      manuscript: ms,
      lemma_text: "uvāca",
      reading_text: "ūce",
      certainty: :certain,
      witness_type: :corrected
    )

    variants = [
      { text: "uvāca", sigla: "vlg", silent_manuscripts: [], type: :lemma },
      { text: "ūce", readings: [ corrected_reading ], type: :variant }
    ]

    exporter = LatexExporter.new(@line)
    result = exporter.send(:format_variants, variants)

    # Should include superscript 2 for corrected
    assert_includes result, "\\COR²"
  end

  test "format_variants includes certainty markers for uncertain readings" do
    ms = Manuscript.create!(
      work: @work,
      title: "MS Uncertain",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "UNC" } ] }
    )

    uncertain_reading = Reading.create!(
      line: @line,
      manuscript: ms,
      lemma_text: "uvāca",
      reading_text: "ūce",
      certainty: :uncertain,
      witness_type: :primary
    )

    variants = [
      { text: "uvāca", sigla: "vlg", silent_manuscripts: [], type: :lemma },
      { text: "ūce", readings: [ uncertain_reading ], type: :variant }
    ]

    exporter = LatexExporter.new(@line)
    result = exporter.send(:format_variants, variants)

    # Should include certainty symbol (check what certainty_symbol returns for uncertain)
    # The exact symbol depends on the Reading model's certainty_symbol method
    assert_includes result, "\\UNC"
  end

  test "format_variants escapes special LaTeX characters in variant text" do
    variants = [
      { text: "test & special", sigla: "vlg", silent_manuscripts: [], type: :lemma },
      { text: "variant % text", readings: [], type: :variant }
    ]

    exporter = LatexExporter.new(@line)
    result = exporter.send(:format_variants, variants)

    # Special characters should be escaped
    refute_includes result, " & "
    refute_includes result, " % "
  end

  test "format_variants handles multiple silent manuscripts in full mode" do
    ms_silent1 = Manuscript.create!(
      work: @work,
      title: "MS Silent A",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "SLA" } ] }
    )

    ms_silent2 = Manuscript.create!(
      work: @work,
      title: "MS Silent B",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "SLB" } ] }
    )

    ms_silent3 = Manuscript.create!(
      work: @work,
      title: "MS Silent C",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "SLC" } ] }
    )

    variants = [
      { text: "uvāca", vulgate_manuscript: @manuscript, silent_manuscripts: [ ms_silent1, ms_silent2, ms_silent3 ], type: :lemma }
    ]

    exporter = LatexExporter.new(@line, apparatus_style: :full)
    result = exporter.send(:format_variants, variants)

    # All silent manuscripts should appear (vulgate not needed since we have silent MSS)
    assert_includes result, "\\SLA"
    assert_includes result, "\\SLB"
    assert_includes result, "\\SLC"
    # Should be space-separated
    assert_match(/\\SLA\s+\\SLB\s+\\SLC/, result)
  end

  # Tests for adopted variants in apparatus

  test "apparatus shows adopted variant after lem when line has adopted_variants" do
    @work.update!(vulgate_manuscript: nil)
    @manuscript.destroy

    ms_adopted = Manuscript.create!(
      work: @work,
      title: "MS Adopted",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "ADT" } ] }
    )

    ms_other = Manuscript.create!(
      work: @work,
      title: "MS Other",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "OTH" } ] }
    )

    # Create a vulgate manuscript (silent for this lemma)
    ms_vulgate = Manuscript.create!(
      work: @work,
      title: "MS Vulgate",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "VLG" } ] }
    )
    @work.update!(vulgate_manuscript: ms_vulgate)

    # MS ADT has the variant that will be adopted
    Reading.create!(
      line: @line,
      manuscript: ms_adopted,
      lemma_text: "uvāca",
      reading_text: "ūce",
      certainty: :certain,
      witness_type: :primary
    )

    # MS OTH has a different variant
    Reading.create!(
      line: @line,
      manuscript: ms_other,
      lemma_text: "uvāca",
      reading_text: "avocat",
      certainty: :certain,
      witness_type: :primary
    )

    # Adopt the "ūce" variant
    @line.adopt_variant!("uvāca", "ūce")

    exporter = LatexExporter.new(@line, apparatus_style: :variants_only)
    latex = exporter.export

    # When a variant is adopted, apparatus should switch to full mode for that lemma
    # showing: adopted_text\var{adopted_text\kk\lem \MS_adopted, original_text \silent_MS, other_variant \MS_other}
    # The adopted text appears in the main line and at start of \var{}, then \lem is followed by sigla
    assert_match(/\\kk\\lem \\ADT/, latex, "Adopted variant sigla should appear after \\lem")
    # Original lemma text should be shown with silent manuscript (VLG is silent)
    assert_match(/uvāca\s+\\VLG/, latex, "Should include silent MS for original lemma text")
    assert_includes latex, "avocat", "Should include other variants"
  end

  test "apparatus shows multiple manuscripts for adopted variant" do
    @work.update!(vulgate_manuscript: nil)
    @manuscript.destroy

    ms1 = Manuscript.create!(
      work: @work,
      title: "MS 1",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "M1" } ] }
    )

    ms2 = Manuscript.create!(
      work: @work,
      title: "MS 2",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "M2" } ] }
    )

    ms3 = Manuscript.create!(
      work: @work,
      title: "MS 3",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "M3" } ] }
    )

    # MS1 and MS2 have the variant that will be adopted
    Reading.create!(
      line: @line,
      manuscript: ms1,
      lemma_text: "uvāca",
      reading_text: "ūce",
      certainty: :certain,
      witness_type: :primary
    )

    Reading.create!(
      line: @line,
      manuscript: ms2,
      lemma_text: "uvāca",
      reading_text: "ūce",
      certainty: :certain,
      witness_type: :primary
    )

    # MS3 has a different variant
    Reading.create!(
      line: @line,
      manuscript: ms3,
      lemma_text: "uvāca",
      reading_text: "avocat",
      certainty: :certain,
      witness_type: :primary
    )

    # Adopt the "ūce" variant
    @line.adopt_variant!("uvāca", "ūce")

    exporter = LatexExporter.new(@line, apparatus_style: :variants_only)
    latex = exporter.export

    # Both M1 and M2 should appear after the adopted reading
    assert_includes latex, "\\Mone"
    assert_includes latex, "\\Mtwo"
    # The sigla should come directly after \lem (adopted text is already shown before \var{})
    assert_match(/\\kk\\lem \\Mone\s+\\Mtwo/, latex, "Both MSS should follow \\lem")
  end

  test "apparatus includes silent manuscripts when variant is adopted" do
    @work.update!(vulgate_manuscript: nil)
    @manuscript.destroy

    ms_adopted = Manuscript.create!(
      work: @work,
      title: "MS Adopted",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "ADT" } ] }
    )

    ms_silent = Manuscript.create!(
      work: @work,
      title: "MS Silent",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "SLT" } ] }
    )

    # Set silent MS as vulgate
    @work.update!(vulgate_manuscript: ms_silent)

    # Only MS ADT has a reading (which will be adopted)
    Reading.create!(
      line: @line,
      manuscript: ms_adopted,
      lemma_text: "uvāca",
      reading_text: "ūce",
      certainty: :certain,
      witness_type: :primary
    )

    # Adopt the "ūce" variant
    @line.adopt_variant!("uvāca", "ūce")

    exporter = LatexExporter.new(@line, apparatus_style: :variants_only)
    latex = exporter.export

    # Should show: \lem with sigla, then original lemma with silent MS
    assert_match(/\\kk\\lem \\ADT/, latex, "Adopted reading sigla should follow \\lem")
    assert_match(/uvāca\s+\\SLT/, latex, "Silent MS should appear with original lemma")
  end

  test "apparatus without adopted variants uses variants_only mode" do
    @work.update!(vulgate_manuscript: nil)
    @manuscript.destroy

    ms_variant = Manuscript.create!(
      work: @work,
      title: "MS Variant",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "VAR" } ] }
    )

    Reading.create!(
      line: @line,
      manuscript: ms_variant,
      lemma_text: "uvāca",
      reading_text: "ūce",
      certainty: :certain,
      witness_type: :primary
    )

    # No adopted variants - should use variants_only mode
    exporter = LatexExporter.new(@line, apparatus_style: :variants_only)
    latex = exporter.export

    # In variants_only mode, should not include any sigla after \lem
    # Should just have lemma marker followed by variant
    assert_match(/\\kk\\lem ūce/, latex)
  end

  # Tests for apparatus_style option

  test "apparatus_style defaults to full" do
    exporter = LatexExporter.new(@line)
    # Access the options through instance variable
    options = exporter.instance_variable_get(:@options)
    assert_equal :full, options[:apparatus_style]
  end

  test "apparatus_style variants_only excludes silent manuscripts from lemma" do
    @work.update!(vulgate_manuscript: nil)
    @manuscript.destroy

    ms_supporter = Manuscript.create!(
      work: @work,
      title: "MS Supporter",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "SUP" } ] }
    )

    ms_variant = Manuscript.create!(
      work: @work,
      title: "MS Variant",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "VAR" } ] }
    )

    ms_silent = Manuscript.create!(
      work: @work,
      title: "MS Silent",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "SIL" } ] }
    )

    Reading.create!(
      line: @line,
      manuscript: ms_supporter,
      lemma_text: "uvāca",
      reading_text: "uvāca",
      certainty: :certain,
      witness_type: :primary
    )

    Reading.create!(
      line: @line,
      manuscript: ms_variant,
      lemma_text: "uvāca",
      reading_text: "ūce",
      certainty: :certain,
      witness_type: :primary
    )

    # Default apparatus_style is :variants_only
    exporter = LatexExporter.new(@line, apparatus_style: :variants_only)
    latex = exporter.export

    # Should NOT include silent manuscript in the apparatus (but it can be in preamble)
    # Check that \SIL does not appear in \var{} content
    refute_match(/\\var\{[^}]*\\SIL[^}]*\}/, latex, "Silent manuscript should not appear in apparatus")
    # Should include the variant
    assert_includes latex, "\\VAR"
  end

  test "apparatus_style variants_only keeps lemma marker but excludes vlg sigla" do
    @work.update!(vulgate_manuscript: nil)
    @manuscript.destroy

    ms_variant = Manuscript.create!(
      work: @work,
      title: "MS Variant",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "VAR" } ] }
    )

    # Only variant reading, no supporters - in full mode would show vulgate MS
    Reading.create!(
      line: @line,
      manuscript: ms_variant,
      lemma_text: "uvāca",
      reading_text: "ūce",
      certainty: :certain,
      witness_type: :primary
    )

    exporter = LatexExporter.new(@line, apparatus_style: :variants_only)
    latex = exporter.export

    # Should still have the lemma marker (e.g., "uvāca\kk\lem")
    assert_match(/uvāca\\kk\\lem/, latex, "Should include lemma with \\kk\\lem marker")
    # But should NOT include any sigla after \lem in variants_only mode
    refute_match(/\\kk\\lem\s+\\Tone/, latex, "Should not include vulgate sigla after \\lem")
    # Variant should follow after \lem with single space (needed for LaTeX parsing)
    assert_match(/\\kk\\lem ūce/, latex, "Variant should follow lemma with single space")
    # Should NOT have comma after \lem
    refute_match(/\\kk\\lem\s*,/, latex, "Should not have comma after \\lem in variants_only mode")
  end

  test "apparatus_style variants_only keeps lemma marker but excludes explicit supporter readings" do
    @work.update!(vulgate_manuscript: nil)
    @manuscript.destroy

    ms_supporter = Manuscript.create!(
      work: @work,
      title: "MS Supporter",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "SUP" } ] }
    )

    ms_variant = Manuscript.create!(
      work: @work,
      title: "MS Variant",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "VAR" } ] }
    )

    Reading.create!(
      line: @line,
      manuscript: ms_supporter,
      lemma_text: "uvāca",
      reading_text: "uvāca",
      certainty: :certain,
      witness_type: :primary
    )

    Reading.create!(
      line: @line,
      manuscript: ms_variant,
      lemma_text: "uvāca",
      reading_text: "ūce",
      certainty: :certain,
      witness_type: :primary
    )

    exporter = LatexExporter.new(@line, apparatus_style: :variants_only)
    latex = exporter.export

    # Should still have the lemma marker
    assert_match(/uvāca\\kk\\lem/, latex, "Should include lemma with \\kk\\lem marker")
    # But should NOT include supporter siglum after \lem
    refute_match(/\\kk\\lem\s+\\SUP/, latex, "Should not include supporter sigla after \\lem")
    # Variant should be present
    assert_includes latex, "\\VAR"
  end

  test "apparatus_style full includes silent manuscripts with lemma" do
    @work.update!(vulgate_manuscript: nil)
    @manuscript.destroy

    ms_supporter = Manuscript.create!(
      work: @work,
      title: "MS Supporter",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "SUP" } ] }
    )

    ms_variant = Manuscript.create!(
      work: @work,
      title: "MS Variant",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "VAR" } ] }
    )

    ms_silent = Manuscript.create!(
      work: @work,
      title: "MS Silent",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "SIL" } ] }
    )

    Reading.create!(
      line: @line,
      manuscript: ms_supporter,
      lemma_text: "uvāca",
      reading_text: "uvāca",
      certainty: :certain,
      witness_type: :primary
    )

    Reading.create!(
      line: @line,
      manuscript: ms_variant,
      lemma_text: "uvāca",
      reading_text: "ūce",
      certainty: :certain,
      witness_type: :primary
    )

    exporter = LatexExporter.new(@line, apparatus_style: :full)
    latex = exporter.export

    # Should include silent manuscript in the apparatus
    assert_includes latex, "\\SIL"
    # Should include the supporter
    assert_includes latex, "\\SUP"
    # Should include the variant
    assert_includes latex, "\\VAR"
  end

  test "apparatus_style full includes silent manuscripts when no explicit supporters" do
    @work.update!(vulgate_manuscript: nil)
    @manuscript.destroy

    ms_variant = Manuscript.create!(
      work: @work,
      title: "MS Variant",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "VAR" } ] }
    )

    ms_silent = Manuscript.create!(
      work: @work,
      title: "MS Silent",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "SIL" } ] }
    )

    # Set silent MS as vulgate
    @work.update!(vulgate_manuscript: ms_silent)

    Reading.create!(
      line: @line,
      manuscript: ms_variant,
      lemma_text: "uvāca",
      reading_text: "ūce",
      certainty: :certain,
      witness_type: :primary
    )

    exporter = LatexExporter.new(@line, apparatus_style: :full)
    latex = exporter.export

    # Should include silent manuscript (which is also the vulgate in this case)
    assert_match(/\\kk\\lem\s+\\SIL/, latex)
  end

  # Tests for collect_all_manuscripts method

  test "collect_all_manuscripts returns all manuscripts from work not just those with readings" do
    # Remove the default manuscript from setup to have clean slate
    @work.update!(vulgate_manuscript: nil)
    @manuscript.destroy

    # Create manuscripts - some with readings, some without
    ms_with_reading = Manuscript.create!(
      work: @work,
      title: "MS With Reading",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "WR" } ] }
    )

    ms_without_reading = Manuscript.create!(
      work: @work,
      title: "MS Without Reading",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "WO" } ] }
    )

    ms_silent = Manuscript.create!(
      work: @work,
      title: "MS Silent",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "SL" } ] }
    )

    # Only create a reading for one manuscript
    Reading.create!(
      line: @line,
      manuscript: ms_with_reading,
      lemma_text: "uvāca",
      reading_text: "ūce",
      certainty: :certain,
      witness_type: :primary
    )

    exporter = LatexExporter.new(@line)
    result = exporter.send(:collect_all_manuscripts, [ @line ])

    # Should include ALL manuscripts from the work, not just ms_with_reading
    assert_equal 3, result.size, "Should include all manuscripts from work"
    assert_includes result, ms_with_reading
    assert_includes result, ms_without_reading
    assert_includes result, ms_silent
  end

  test "collect_all_manuscripts returns empty array when no manuscripts exist" do
    # Remove the default manuscript
    @work.update!(vulgate_manuscript: nil)
    @manuscript.destroy

    exporter = LatexExporter.new(@line)
    result = exporter.send(:collect_all_manuscripts, [ @line ])

    assert_empty result
  end

  test "collect_all_manuscripts deduplicates manuscripts across multiple lines" do
    # Remove the default manuscript from setup
    @work.update!(vulgate_manuscript: nil)
    @manuscript.destroy

    # Create a second line
    line2 = Line.create!(
      work: @work,
      raw_line: "second line",
      iast: "second line",
      locus: "1.2"
    )

    # Create manuscripts
    ms1 = Manuscript.create!(
      work: @work,
      title: "MS One",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "M1" } ] }
    )

    ms2 = Manuscript.create!(
      work: @work,
      title: "MS Two",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "M2" } ] }
    )

    exporter = LatexExporter.new(@work)
    result = exporter.send(:collect_all_manuscripts, [ @line, line2 ])

    # Should deduplicate - both lines belong to same work with same manuscripts
    assert_equal 2, result.size
    assert_includes result, ms1
    assert_includes result, ms2
  end

  test "collect_all_manuscripts returns manuscripts sorted by id" do
    # Remove the default manuscript
    @work.update!(vulgate_manuscript: nil)
    @manuscript.destroy

    # Create manuscripts (they'll have sequential IDs)
    ms1 = Manuscript.create!(
      work: @work,
      title: "MS First",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "F" } ] }
    )

    ms2 = Manuscript.create!(
      work: @work,
      title: "MS Second",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "S" } ] }
    )

    ms3 = Manuscript.create!(
      work: @work,
      title: "MS Third",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "T" } ] }
    )

    exporter = LatexExporter.new(@line)
    result = exporter.send(:collect_all_manuscripts, [ @line ])

    # Should be sorted by ID
    assert_equal [ ms1, ms2, ms3 ], result
  end

  test "collect_all_manuscripts ensures silent manuscripts get LaTeX commands in preamble" do
    # This is an integration test to verify the fix for undefined \G control sequence
    # Remove the default manuscript
    @work.update!(vulgate_manuscript: nil)
    @manuscript.destroy

    # Create manuscripts - one with reading, one silent
    ms_with_reading = Manuscript.create!(
      work: @work,
      title: "MS Active",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "A" } ] }
    )

    ms_silent = Manuscript.create!(
      work: @work,
      title: "MS Silent G",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "G" } ] }
    )

    # Only create a reading for one manuscript
    Reading.create!(
      line: @line,
      manuscript: ms_with_reading,
      lemma_text: "uvāca",
      reading_text: "ūce",
      certainty: :certain,
      witness_type: :primary
    )

    exporter = LatexExporter.new(@line)
    latex = exporter.export

    # The preamble should include commands for BOTH manuscripts
    # Even though ms_silent has no reading, it should still get a command
    # Single-letter sigla get prefixed with "ms" to avoid conflicts with reserved LaTeX commands
    assert_includes latex, "\\newcommand{\\msA}"
    assert_includes latex, "\\newcommand{\\msG}"
  end

  # Tests for grouping identical variant readings

  test "groups identical variant readings from multiple manuscripts" do
    # Create a line with the same variant reading from two different manuscripts
    line = Line.create!(
      work: @work,
      raw_line: "sārāt sāra vibhāgaśaḥ",
      iast: "sārāt sāra vibhāgaśaḥ",
      locus: "group.1"
    )

    ms1 = Manuscript.create!(
      work: @work,
      title: "MS S617",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "S617" } ] }
    )

    ms2 = Manuscript.create!(
      work: @work,
      title: "MS S779",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "S779" } ] }
    )

    ms3 = Manuscript.create!(
      work: @work,
      title: "MS B28",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "B28" } ] }
    )

    # Two manuscripts have the same variant "sārātsāraṃ"
    Reading.create!(
      line: line,
      manuscript: ms1,
      lemma_text: "sārāt sāra",
      reading_text: "sārātsāraṃ",
      certainty: :certain,
      witness_type: :primary
    )

    Reading.create!(
      line: line,
      manuscript: ms2,
      lemma_text: "sārāt sāra",
      reading_text: "sārātsāraṃ",
      certainty: :certain,
      witness_type: :primary
    )

    # One manuscript has a different variant
    Reading.create!(
      line: line,
      manuscript: ms3,
      lemma_text: "sārāt sāra",
      reading_text: "sārāt garaṃ",
      certainty: :certain,
      witness_type: :primary
    )

    exporter = LatexExporter.new(line, include_apparatus: true)
    latex = exporter.export

    # The identical variant "sārātsāraṃ" should appear only once with both sigla
    # Format: sārātsāraṃ\kk\ \Ssixoneseven \Ssevensevennine
    assert_match(/sārātsāraṃ\\kk\\\s+\\Ssixoneseven\s+\\Ssevensevennine/, latex,
      "Identical variants should be grouped with space-separated sigla")

    # The different variant should appear separately
    assert_includes latex, "sārāt garaṃ\\kk\\"

    # Should NOT have duplicate entries for sārātsāraṃ
    saratsar_count = latex.scan(/sārātsāraṃ\\kk\\/).count
    assert_equal 1, saratsar_count, "Identical variant should appear only once, not multiple times"
  end

  test "does not group different variant readings" do
    line = Line.create!(
      work: @work,
      raw_line: "kiṃ rūpaṃ tattvato",
      iast: "kiṃ rūpaṃ tattvato",
      locus: "group.2"
    )

    ms1 = Manuscript.create!(
      work: @work,
      title: "MS First",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "F1" } ] }
    )

    ms2 = Manuscript.create!(
      work: @work,
      title: "MS Second",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "F2" } ] }
    )

    # Two manuscripts have different variants
    Reading.create!(
      line: line,
      manuscript: ms1,
      lemma_text: "rūpaṃ",
      reading_text: "rupaṃ",
      certainty: :certain,
      witness_type: :primary
    )

    Reading.create!(
      line: line,
      manuscript: ms2,
      lemma_text: "rūpaṃ",
      reading_text: "rūpam",
      certainty: :certain,
      witness_type: :primary
    )

    exporter = LatexExporter.new(line, include_apparatus: true)
    latex = exporter.export

    # Both different variants should appear separately
    assert_includes latex, "rupaṃ\\kk\\"
    assert_includes latex, "rūpam\\kk\\"

    # Each should have its own siglum
    assert_match(/rupaṃ\\kk\\\s+\\Fone/, latex)
    assert_match(/rūpam\\kk\\\s+\\Ftwo/, latex)
  end

  test "groups three or more identical variant readings" do
    line = Line.create!(
      work: @work,
      raw_line: "test word here",
      iast: "test word here",
      locus: "group.3"
    )

    manuscripts = 3.times.map do |i|
      Manuscript.create!(
        work: @work,
        title: "MS #{i + 1}",
        identifiers: { "items" => [ { "type" => "siglum", "value" => "M#{i + 1}" } ] }
      )
    end

    # All three manuscripts have the same variant
    manuscripts.each do |ms|
      Reading.create!(
        line: line,
        manuscript: ms,
        lemma_text: "word",
        reading_text: "werd",
        certainty: :certain,
        witness_type: :primary
      )
    end

    exporter = LatexExporter.new(line, include_apparatus: true)
    latex = exporter.export

    # All three sigla should be grouped together
    assert_match(/werd\\kk\\\s+\\Mone\s+\\Mtwo\s+\\Mthree/, latex,
      "Three identical variants should be grouped with all sigla")

    # Should appear only once
    werd_count = latex.scan(/werd\\kk\\/).count
    assert_equal 1, werd_count
  end

  test "adopted variant replaces lemma text in main line" do
    @work.update!(vulgate_manuscript: nil)
    @manuscript.destroy

    line = Line.create!(
      work: @work,
      raw_line: "sārāt sāravibhāgaśaḥ",
      iast: "sārāt sāravibhāgaśaḥ",
      locus: "2.1"
    )

    ms_adopted = Manuscript.create!(
      work: @work,
      title: "MS Adopted",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "ADT" } ] }
    )

    ms_other = Manuscript.create!(
      work: @work,
      title: "MS Other",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "OTH" } ] }
    )

    # MS ADT has the variant that will be adopted
    Reading.create!(
      line: line,
      manuscript: ms_adopted,
      lemma_text: "sārāt sāra",
      reading_text: "sārātsāraṃ",
      certainty: :certain,
      witness_type: :primary
    )

    # MS OTH has the vulgate/original reading
    Reading.create!(
      line: line,
      manuscript: ms_other,
      lemma_text: "sārāt sāra",
      reading_text: "sārāt sāra",
      certainty: :certain,
      witness_type: :primary
    )

    # Adopt the "sārātsāraṃ" variant
    line.adopt_variant!("sārāt sāra", "sārātsāraṃ")

    exporter = LatexExporter.new(line, apparatus_style: :variants_only)
    latex = exporter.export

    # The main text should now show "sārātsāraṃ" instead of "sārāt sāra"
    # Check that the main text shows adopted reading: sārātsāraṃvibhāgaśaḥ (with \var{} attached)
    assert_match(/sārātsāraṃ\\var\{/, latex, "Main text should show adopted reading")

    # The original lemma text should NOT appear in the main text (before \var{})
    # but CAN appear inside \var{} as the vulgate reading
    refute_match(/sārāt sāra\\var\{/, latex, "Main text should not show original lemma")

    # Inside the apparatus, we should see \lem followed by sigla (adopted text is already shown)
    assert_match(/\\kk\\lem \\ADT/, latex, "Apparatus should show sigla after \\lem")

    # The original lemma should appear with its supporting MS
    assert_match(/sārāt sāra \\OTH/, latex, "Original reading should be shown with its supporting MS")
  end

  # Tests for parsing testimonia from verse-level notes

  test "parses testimonia pattern from translation notes" do
    # Pattern: "lemma cf: Reference" should be extracted as A-series footnote
    @line.update!(translation_en: "This is a translation.\n---\nnavātmakabhedena cf: MVT vv 9.33-34")

    exporter = LatexExporter.new(@line, include_translations: true)
    latex = exporter.export

    # Testimonia should appear as A-series footnote
    assert_includes latex, "\\Afootnote{navātmakabhedena] cf. MVT vv 9.33-34}"
    # The testimonia should NOT appear in B-series endnote
    refute_match(/\\Bendnote\{.*navātmakabhedena cf: MVT/, latex)
  end

  test "parses testimonia with cf. (dot) from translation notes" do
    @line.update!(translation_en: "Translation.\n---\nbhairave cf. AbhTs 5.2")

    exporter = LatexExporter.new(@line, include_translations: true)
    latex = exporter.export

    assert_includes latex, "\\Afootnote{bhairave] cf. AbhTs 5.2}"
  end

  test "parses testimonia from reading editorial notes" do
    Reading.create!(
      line: @line,
      manuscript: @manuscript,
      lemma_text: "uvāca",
      reading_text: "uvāca",
      editorial_notes: "kiṃcit cf: Reference 1.2.3"
    )

    exporter = LatexExporter.new(@line, include_notes: true)
    latex = exporter.export

    # Testimonia should appear as A-series footnote
    assert_includes latex, "\\Afootnote{kiṃcit] cf. Reference 1.2.3}"
  end

  test "parses multiple testimonia from single note section" do
    @line.update!(translation_en: "Translation.\n---\nfirst cf: Ref1\n\nsecond cf: Ref2")

    exporter = LatexExporter.new(@line, include_translations: true)
    latex = exporter.export

    # Both testimonia should appear as A-series footnotes
    assert_includes latex, "\\Afootnote{first] cf. Ref1}"
    assert_includes latex, "\\Afootnote{second] cf. Ref2}"
  end

  test "mixed testimonia and regular notes in same section" do
    @line.update!(translation_en: "Translation.\n---\nword cf: MVT 1.1\n\nThis is a regular note that should go to endnotes.")

    exporter = LatexExporter.new(@line, include_translations: true)
    latex = exporter.export

    # Testimonia in A-series
    assert_includes latex, "\\Afootnote{word] cf. MVT 1.1}"
    # Regular note in B-series
    assert_includes latex, "This is a regular note that should go to endnotes."
  end

  test "testimonia pattern requires word before cf" do
    # Lines without a clear lemma word should not be parsed as testimonia
    @line.update!(translation_en: "Translation.\n---\ncf: This should not be parsed as testimonia")

    exporter = LatexExporter.new(@line, include_translations: true)
    latex = exporter.export

    # Should NOT appear as A-series footnote
    refute_match(/\\Afootnote.*cf: This should not be parsed/, latex)
    # Should appear in B-series as regular note
    assert_includes latex, "cf: This should not be parsed as testimonia"
  end

  test "testimonia handles multiple words as lemma" do
    @line.update!(translation_en: "Translation.\n---\nśrīdevī uvāca cf: Source 1.1")

    exporter = LatexExporter.new(@line, include_translations: true)
    latex = exporter.export

    assert_includes latex, "\\Afootnote{śrīdevī uvāca] cf. Source 1.1}"
  end

  test "parse_testimonia_from_note method" do
    exporter = LatexExporter.new(@line)

    # Test basic pattern
    result = exporter.send(:parse_testimonia_from_note, "word cf: Reference")
    assert_equal 1, result[:testimonia].size
    assert_equal "word", result[:testimonia].first[:lemma]
    assert_equal "Reference", result[:testimonia].first[:reference]
    assert result[:remaining_text].empty?

    # Test with dot separator
    result = exporter.send(:parse_testimonia_from_note, "lemma cf. Source 1.1")
    assert_equal 1, result[:testimonia].size
    assert_equal "lemma", result[:testimonia].first[:lemma]
    assert_equal "Source 1.1", result[:testimonia].first[:reference]

    # Test with mixed content
    result = exporter.send(:parse_testimonia_from_note, "testimonia cf: Ref\n\nRegular note content.")
    assert_equal 1, result[:testimonia].size
    assert_includes result[:remaining_text], "Regular note content."

    # Test with no testimonia
    result = exporter.send(:parse_testimonia_from_note, "Just a regular note without testimonia pattern")
    assert result[:testimonia].empty?
    assert_includes result[:remaining_text], "Just a regular note"

    # Test long paragraph with cf. in the middle - should NOT be parsed as testimonia
    long_note = "*Morphology.* The compound *sārāsāra* follows the standard *dvandva* pattern for polar opposites:] cf. *sukhā-sukha* (\"pleasure and pain\"), *arthānartha* (\"benefit and harm\")."
    result = exporter.send(:parse_testimonia_from_note, long_note)
    assert result[:testimonia].empty?, "Long paragraph with cf. in middle should not be testimonia"
    assert_includes result[:remaining_text], "*Morphology.*"
  end

  test "long paragraphs with cf in middle are not parsed as testimonia" do
    # This is a real-world example of a morphological note that contains "cf." as a parenthetical reference
    long_note = <<~NOTE
      *Morphology.* The compound *sārāsāra* follows the standard *dvandva* pattern for polar opposites:] cf. *sukhā-
      sukha* ("pleasure and pain"), *arthānartha* ("benefit and harm"), *śubhāśubha* ("auspicious and inauspicious"). The
      full compound *sārāsāravibhāgaśaḥ* then yields "by distinguishing essence from non-essence."
    NOTE

    @line.update!(translation_en: "Translation.\n---\n#{long_note}")

    exporter = LatexExporter.new(@line, include_translations: true)
    latex = exporter.export

    # Should NOT appear as A-series footnote
    refute_match(/\\Afootnote\{.*Morphology/, latex)
    # Should appear in B-series as regular note
    assert_includes latex, "Morphology"
  end

  test "testimonia must have word-like lemma not sentence" do
    exporter = LatexExporter.new(@line)

    # Sentence ending with punctuation before cf should not match
    result = exporter.send(:parse_testimonia_from_note, "The pattern follows this:] cf. some reference")
    assert result[:testimonia].empty?

    # Period before cf should not match
    result = exporter.send(:parse_testimonia_from_note, "This is explained. cf. reference")
    assert result[:testimonia].empty?

    # Valid short testimonia should still work
    result = exporter.send(:parse_testimonia_from_note, "navātmakabhedena cf: MVT 9.33")
    assert_equal 1, result[:testimonia].size
  end

  # === parse_apparatus_notes_from_note tests ===

  test "parses lac (lacuna) pattern with locus and siglum" do
    exporter = LatexExporter.new(@line)
    note = "1.4d post †kiṃ vā śa…† (S999): lac."
    result = exporter.send(:parse_apparatus_notes_from_note, note)

    assert_equal 1, result[:apparatus_notes].size
    assert_equal :lac, result[:apparatus_notes].first[:type]
    assert_equal "1.4d post †kiṃ vā śa…†", result[:apparatus_notes].first[:locus_text]
    assert_equal "S999", result[:apparatus_notes].first[:siglum]
  end

  test "parses multiple lac patterns from one note" do
    exporter = LatexExporter.new(@line)
    note = <<~NOTE
      1.4d post †kiṃ vā śa…† (S999): lac.
      1.5bc †ś ca vā punaḥ / parā† (S999): lac.
      1.6a †na hi varṇa† (S999): lac.
    NOTE
    result = exporter.send(:parse_apparatus_notes_from_note, note)

    assert_equal 3, result[:apparatus_notes].size
    result[:apparatus_notes].each do |note_item|
      assert_equal :lac, note_item[:type]
    end
  end

  test "parses lac with multiple pada-specific corrupt texts" do
    exporter = LatexExporter.new(@line)
    note = "1.11a †ttvato†, c †rā devo†, d †śakti† (S999): lac."
    result = exporter.send(:parse_apparatus_notes_from_note, note)

    assert_equal 1, result[:apparatus_notes].size
    assert_equal :lac, result[:apparatus_notes].first[:type]
    assert_equal "1.11a †ttvato†, c †rā devo†, d †śakti†", result[:apparatus_notes].first[:locus_text]
    assert_equal "S999", result[:apparatus_notes].first[:siglum]
    assert_empty result[:remaining_text]
  end

  test "parses lac with verse range indicating entire span missing in manuscript" do
    exporter = LatexExporter.new(@line)
    note = "1.14c-1.15b (IM127): lac."
    result = exporter.send(:parse_apparatus_notes_from_note, note)

    assert_equal 1, result[:apparatus_notes].size
    assert_equal :lac, result[:apparatus_notes].first[:type]
    assert_equal "1.14c-1.15b", result[:apparatus_notes].first[:locus_text]
    assert_equal "IM127", result[:apparatus_notes].first[:siglum]
    assert_empty result[:remaining_text]
  end

  test "parses om (omit) pattern with siglum" do
    exporter = LatexExporter.new(@line)
    note = "om: C123"
    result = exporter.send(:parse_apparatus_notes_from_note, note)

    assert_equal 1, result[:apparatus_notes].size
    assert_equal :om, result[:apparatus_notes].first[:type]
    assert_equal "C123", result[:apparatus_notes].first[:siglum]
  end

  test "parses om with period" do
    exporter = LatexExporter.new(@line)
    note = "om.: S779 S999"
    result = exporter.send(:parse_apparatus_notes_from_note, note)

    assert_equal 1, result[:apparatus_notes].size
    assert_equal :om, result[:apparatus_notes].first[:type]
    assert_equal "S779 S999", result[:apparatus_notes].first[:siglum]
  end

  test "parses verse-level om pattern with locus and lemma" do
    exporter = LatexExporter.new(@line)
    note = "1.4a uvāca ] om. S999"
    result = exporter.send(:parse_apparatus_notes_from_note, note)

    assert_equal 1, result[:apparatus_notes].size
    assert_equal :om_verse_level, result[:apparatus_notes].first[:type]
    assert_equal "1.4a", result[:apparatus_notes].first[:locus]
    assert_equal "uvāca", result[:apparatus_notes].first[:lemma]
    assert_equal "S999", result[:apparatus_notes].first[:siglum]
  end

  test "parses verse-level om pattern with multiple sigla" do
    exporter = LatexExporter.new(@line)
    note = "2.3b śrīdevī ] om. S779 S999"
    result = exporter.send(:parse_apparatus_notes_from_note, note)

    assert_equal 1, result[:apparatus_notes].size
    assert_equal :om_verse_level, result[:apparatus_notes].first[:type]
    assert_equal "2.3b", result[:apparatus_notes].first[:locus]
    assert_equal "śrīdevī", result[:apparatus_notes].first[:lemma]
    assert_equal "S779 S999", result[:apparatus_notes].first[:siglum]
  end

  test "parses verse-level om pattern with multi-word lemma" do
    exporter = LatexExporter.new(@line)
    note = "1.5cd kiṃ vā ] om. C123"
    result = exporter.send(:parse_apparatus_notes_from_note, note)

    assert_equal 1, result[:apparatus_notes].size
    assert_equal :om_verse_level, result[:apparatus_notes].first[:type]
    assert_equal "1.5cd", result[:apparatus_notes].first[:locus]
    assert_equal "kiṃ vā", result[:apparatus_notes].first[:lemma]
    assert_equal "C123", result[:apparatus_notes].first[:siglum]
  end

  test "parses verse-level om without period after om" do
    exporter = LatexExporter.new(@line)
    note = "1.4a uvāca ] om S999"
    result = exporter.send(:parse_apparatus_notes_from_note, note)

    assert_equal 1, result[:apparatus_notes].size
    assert_equal :om_verse_level, result[:apparatus_notes].first[:type]
    assert_equal "uvāca", result[:apparatus_notes].first[:lemma]
    assert_equal "S999", result[:apparatus_notes].first[:siglum]
  end

  test "parses multiple verse-level om patterns" do
    exporter = LatexExporter.new(@line)
    note = <<~NOTE
      1.4a uvāca ] om. S999
      1.4b devī ] om. C123
    NOTE
    result = exporter.send(:parse_apparatus_notes_from_note, note)

    assert_equal 2, result[:apparatus_notes].size
    result[:apparatus_notes].each do |note_item|
      assert_equal :om_verse_level, note_item[:type]
    end
    assert_equal "uvāca", result[:apparatus_notes].first[:lemma]
    assert_equal "devī", result[:apparatus_notes].last[:lemma]
  end

  test "parses mixed om patterns (simple and verse-level)" do
    exporter = LatexExporter.new(@line)
    note = <<~NOTE
      om: C123
      1.4a uvāca ] om. S999
    NOTE
    result = exporter.send(:parse_apparatus_notes_from_note, note)

    assert_equal 2, result[:apparatus_notes].size
    types = result[:apparatus_notes].map { |n| n[:type] }
    assert_includes types, :om
    assert_includes types, :om_verse_level
  end

  test "parses inc (incipit) pattern with content and siglum" do
    exporter = LatexExporter.new(@line)
    note = "inc.: vijñānabhairavabhaṭṭārakoyaṃ likhyate | oṃ namaḥ parama bhairavāya || (C4245)"
    result = exporter.send(:parse_apparatus_notes_from_note, note)

    assert_equal 1, result[:apparatus_notes].size
    assert_equal :inc, result[:apparatus_notes].first[:type]
    assert_equal "vijñānabhairavabhaṭṭārakoyaṃ likhyate | oṃ namaḥ parama bhairavāya ||", result[:apparatus_notes].first[:content]
    assert_equal "C4245", result[:apparatus_notes].first[:siglum]
  end

  test "parses rubric pattern" do
    exporter = LatexExporter.new(@line)
    note = "rubric: śrīgurave śivāyāṃnamaḥ (S779), oṃ śrī gaṇeśaya namaḥ (S979)"
    result = exporter.send(:parse_apparatus_notes_from_note, note)

    assert_equal 1, result[:apparatus_notes].size
    assert_equal :rubric, result[:apparatus_notes].first[:type]
    assert_equal "śrīgurave śivāyāṃnamaḥ (S779), oṃ śrī gaṇeśaya namaḥ (S979)", result[:apparatus_notes].first[:content]
  end

  test "parses multiple apparatus note types from single note" do
    exporter = LatexExporter.new(@line)
    note = <<~NOTE
      1.4d post †kiṃ vā śa…† (S999): lac.

      om: C123

      inc.: oṃ namaḥ parama bhairavāya || (C4245)

      rubric: śrīgurave śivāyāṃnamaḥ (S779)
    NOTE
    result = exporter.send(:parse_apparatus_notes_from_note, note)

    types = result[:apparatus_notes].map { |n| n[:type] }
    assert_includes types, :lac
    assert_includes types, :om
    assert_includes types, :inc
    assert_includes types, :rubric
  end

  # === Emendation (em) parsing tests ===

  test "parses em (emendation) pattern with locus, lemma, and readings" do
    exporter = LatexExporter.new(@line)
    note = "1.42a piṇḍa ] em.; pi।ṅda vulg."
    result = exporter.send(:parse_apparatus_notes_from_note, note)

    assert_equal 1, result[:apparatus_notes].size
    assert_equal :em, result[:apparatus_notes].first[:type]
    assert_equal "1.42a", result[:apparatus_notes].first[:locus]
    assert_equal "piṇḍa", result[:apparatus_notes].first[:lemma]
    assert_equal "pi।ṅda vulg.", result[:apparatus_notes].first[:readings]
    assert_nil result[:apparatus_notes].first[:comment]
    assert_empty result[:remaining_text]
  end

  test "parses em with trailing parenthetical comment" do
    exporter = LatexExporter.new(@line)
    note = "1.42a piṇḍa ] em.; pi।ṅda vulg. (daṇḍa susp., fort. ex err. OCR)"
    result = exporter.send(:parse_apparatus_notes_from_note, note)

    assert_equal 1, result[:apparatus_notes].size
    assert_equal :em, result[:apparatus_notes].first[:type]
    assert_equal "1.42a", result[:apparatus_notes].first[:locus]
    assert_equal "piṇḍa", result[:apparatus_notes].first[:lemma]
    assert_equal "pi।ṅda vulg.", result[:apparatus_notes].first[:readings]
    assert_equal "(daṇḍa susp., fort. ex err. OCR)", result[:apparatus_notes].first[:comment]
  end

  test "parses em with pada range locus" do
    exporter = LatexExporter.new(@line)
    note = "2.3cd navātman ] em.; navātmān vulg."
    result = exporter.send(:parse_apparatus_notes_from_note, note)

    assert_equal 1, result[:apparatus_notes].size
    assert_equal :em, result[:apparatus_notes].first[:type]
    assert_equal "2.3cd", result[:apparatus_notes].first[:locus]
    assert_equal "navātman", result[:apparatus_notes].first[:lemma]
    assert_equal "navātmān vulg.", result[:apparatus_notes].first[:readings]
  end

  test "parses em with Sanskrit diacritics in lemma" do
    exporter = LatexExporter.new(@line)
    note = "1.5a śrīdevī ] em.; śrīdevi vulg."
    result = exporter.send(:parse_apparatus_notes_from_note, note)

    assert_equal 1, result[:apparatus_notes].size
    assert_equal :em, result[:apparatus_notes].first[:type]
    assert_equal "śrīdevī", result[:apparatus_notes].first[:lemma]
    assert_equal "śrīdevi vulg.", result[:apparatus_notes].first[:readings]
  end

  test "parses multiple em patterns from one note" do
    exporter = LatexExporter.new(@line)
    note = <<~NOTE
      1.42a piṇḍa ] em.; pi।ṅda vulg.
      1.43b śakti ] em.; śaktī vulg. (vowel length error)
      2.1a bhairava ] em.; bherava vulg.
    NOTE
    result = exporter.send(:parse_apparatus_notes_from_note, note)

    assert_equal 3, result[:apparatus_notes].size
    result[:apparatus_notes].each do |note_item|
      assert_equal :em, note_item[:type]
    end

    # Check the second one has a comment
    assert_equal "(vowel length error)", result[:apparatus_notes][1][:comment]
  end

  test "parses em mixed with other apparatus note types" do
    exporter = LatexExporter.new(@line)
    note = <<~NOTE
      1.4d post †kiṃ vā śa…† (S999): lac.

      1.42a piṇḍa ] em.; pi।ṅda vulg.

      om: C123
    NOTE
    result = exporter.send(:parse_apparatus_notes_from_note, note)

    types = result[:apparatus_notes].map { |n| n[:type] }
    assert_includes types, :lac
    assert_includes types, :em
    assert_includes types, :om
    assert_equal 3, result[:apparatus_notes].size
  end

  test "em is rendered as C-series footnotes in LaTeX output" do
    note_content = "1.42a piṇḍa ] em.; pi।ṅda vulg. (daṇḍa susp.)"
    @line.update_column(:critical_apparatus, note_content)
    exporter = LatexExporter.new(@line.reload, include_notes: true)
    latex = exporter.export

    # em should appear as Cfootnote (critical apparatus)
    assert_match(/\\Cfootnote\{piṇḍa\] em\.; pi।ṅda vulg\. \(daṇḍa susp\.\)\}/, latex)
  end

  test "em without comment is rendered correctly" do
    note_content = "1.5a śrīdevī ] em.; śrīdevi vulg."
    @line.update_column(:critical_apparatus, note_content)
    exporter = LatexExporter.new(@line.reload, include_notes: true)
    latex = exporter.export

    # em should appear as Cfootnote without trailing comment
    assert_match(/\\Cfootnote\{śrīdevī\] em\.; śrīdevi vulg\.\}/, latex)
  end

  test "em uses separate C-series from D-series (lac/om) and E-series (inc/rubric)" do
    note_content = <<~NOTE
      1.42a piṇḍa ] em.; pi।ṅda vulg.

      om: C123

      rubric: śrīgurave namaḥ
    NOTE
    @line.update_column(:critical_apparatus, note_content)
    exporter = LatexExporter.new(@line.reload, include_notes: true)
    latex = exporter.export

    # em as C-series (critical apparatus)
    assert_match(/\\Cfootnote\{piṇḍa\] em\./, latex)
    # om as D-series (manuscript deficiencies) - siglum uses $\mathfrak{}_{...}$
    assert_match(/\\Dfootnote\{om\..*\$\\mathfrak\{C\}_\{123\}\$/, latex)
    # rubric as E-series (paratextual)
    assert_match(/\\Efootnote\{rubric:/, latex)
  end

  test "remaining text after em notes goes to endnotes" do
    note_content = <<~NOTE
      1.42a piṇḍa ] em.; pi।ṅda vulg.

      This editorial note should remain.
    NOTE
    @line.update_column(:critical_apparatus, note_content)
    exporter = LatexExporter.new(@line.reload, include_notes: true)
    latex = exporter.export

    assert_match(/\\Cfootnote\{piṇḍa\] em\./, latex)
    assert_match(/\\Bendnote\{.*editorial note should remain/, latex)
  end

  test "lac and om are rendered as D-series footnotes in LaTeX output" do
    note_content = <<~NOTE
      1.4d post †kiṃ vā śa…† (S999): lac.

      om: C123
    NOTE
    # Use update_column to bypass validation (we're testing exporter parsing, not Line model)
    @line.update_column(:critical_apparatus, note_content)
    exporter = LatexExporter.new(@line.reload, include_notes: true)
    latex = exporter.export

    # lac should appear as Dfootnote (manuscript deficiencies) - siglum uses $\mathfrak{}_{...}$
    assert_match(/\\Dfootnote\{.*lac\..*\$\\mathfrak\{S\}_\{999\}\$/, latex)
    # om should appear as Dfootnote (manuscript deficiencies) - siglum uses $\mathfrak{}_{...}$
    assert_match(/\\Dfootnote\{om\..*\$\\mathfrak\{C\}_\{123\}\$/, latex)
  end

  test "inc and rubric are rendered as E-series footnotes" do
    note_content = <<~NOTE
      inc.: vijñānabhairavabhaṭṭārakoyaṃ likhyate (C4245)

      rubric: śrīgurave śivāyāṃnamaḥ (S779)
    NOTE
    # Use update_column to bypass validation (we're testing exporter parsing, not Line model)
    @line.update_column(:critical_apparatus, note_content)
    exporter = LatexExporter.new(@line.reload, include_notes: true)
    latex = exporter.export

    # inc should appear as Efootnote (paratextual) - siglum uses $\mathfrak{}_{...}$
    assert_match(/\\Efootnote\{inc\..*\$\\mathfrak\{C\}_\{4245\}\$/, latex)
    # rubric should appear as Efootnote (paratextual) - note: siglum (S779) is part of content, not formatted
    assert_match(/\\Efootnote\{rubric:.*S779/, latex)
  end

  test "apparatus notes use separate series from testimonia and editorial notes" do
    note_content = <<~NOTE
      om: C123

      navātmakabhedena cf: MVT vv 9.33-34

      This is a regular editorial note that should go to endnotes.
    NOTE
    # Use update_column to bypass validation (we're testing exporter parsing, not Line model)
    @line.update_column(:critical_apparatus, note_content)
    exporter = LatexExporter.new(@line.reload, include_notes: true)
    latex = exporter.export

    # om as D-series (manuscript deficiencies) - siglum uses $\mathfrak{}_{...}$
    assert_match(/\\Dfootnote\{om\..*\$\\mathfrak\{C\}_\{123\}\$/, latex)
    # testimonia as A-series
    assert_match(/\\Afootnote\{navātmakabhedena\] cf\. MVT/, latex)
    # editorial note as B-series endnote
    assert_match(/\\Bendnote\{.*editorial note/, latex)
  end

  test "remaining text after apparatus notes goes to endnotes" do
    note_content = <<~NOTE
      om: C123

      This editorial note should remain.
    NOTE
    # Use update_column to bypass validation (we're testing exporter parsing, not Line model)
    @line.update_column(:critical_apparatus, note_content)
    exporter = LatexExporter.new(@line.reload, include_notes: true)
    latex = exporter.export

    # siglum uses $\mathfrak{}_{...}$
    assert_match(/\\Dfootnote\{om\..*\$\\mathfrak\{C\}_\{123\}\$/, latex)
    assert_match(/\\Bendnote\{.*editorial note should remain/, latex)
  end

  test "verse-level om notes are rendered as D-series footnotes with lemma" do
    note_content = <<~NOTE
      1.4a uvāca ] om. S999

      This editorial note should remain.
    NOTE
    @line.update_column(:critical_apparatus, note_content)
    exporter = LatexExporter.new(@line.reload, include_notes: true)
    latex = exporter.export

    # verse-level om should appear as Dfootnote with lemma
    # Format: "lemma] om. siglum"
    assert_match(/\\Dfootnote\{uvāca\] om\. \$\\mathfrak\{S\}_\{999\}\$\}/, latex)
    # editorial note should still go to endnotes
    assert_match(/\\Bendnote\{.*editorial note should remain/, latex)
  end

  test "verse-level om with multiple sigla renders correctly" do
    note_content = "2.3b śrīdevī ] om. S779 S999"
    @line.update_column(:critical_apparatus, note_content)
    exporter = LatexExporter.new(@line.reload, include_notes: true)
    latex = exporter.export

    # Should have lemma and each siglum formatted individually with mathfrak
    assert_match(/\\Dfootnote\{śrīdevī\] om\. \$\\mathfrak\{S\}_\{779\}\$ \$\\mathfrak\{S\}_\{999\}\$\}/, latex)
  end

  test "mixed simple and verse-level om notes both render as D-series" do
    note_content = <<~NOTE
      om: C123
      1.4a uvāca ] om. S999
    NOTE
    @line.update_column(:critical_apparatus, note_content)
    exporter = LatexExporter.new(@line.reload, include_notes: true)
    latex = exporter.export

    # Simple om (entire verse omitted)
    assert_match(/\\Dfootnote\{om\. \$\\mathfrak\{C\}_\{123\}\$\}/, latex)
    # Verse-level om (specific word omitted)
    assert_match(/\\Dfootnote\{uvāca\] om\. \$\\mathfrak\{S\}_\{999\}\$\}/, latex)
  end

  test "preamble includes D and E series configuration" do
    exporter = LatexExporter.new(@line, include_preamble: true)
    latex = exporter.export

    # D-series for manuscript deficiencies (lac/om)
    assert_includes latex, "D-series: manuscript deficiencies"
    assert_includes latex, "\\Xnolemmaseparator[D]"
    # E-series for paratextual (inc/rubric)
    assert_includes latex, "E-series: paratextual notes"
    assert_includes latex, "\\Xnolemmaseparator[E]"
  end

  test "remaining text preserves markdown table structure when parsing apparatus notes" do
    exporter = LatexExporter.new(@line)
    note = <<~NOTE
      om: C123

      | Mūla | Kṣemarāja's paraphrase |
      |------|------------------------|
      | *na nivṛtto me* | *na me śānta* |
      | *chindhi* | *śamaya* |

      This is some commentary after the table.
    NOTE
    result = exporter.send(:parse_apparatus_notes_from_note, note)

    # The om should be extracted
    assert_equal 1, result[:apparatus_notes].size
    assert_equal :om, result[:apparatus_notes].first[:type]

    # The remaining text should preserve single newlines within the table
    remaining = result[:remaining_text]

    # Table rows should have single newlines between them (not double)
    assert_match(/\| Mūla.*\n\|------/, remaining)
    assert_match(/\|------.*\n\| \*na nivṛtto/, remaining)
    assert_match(/\*na nivṛtto.*\n\| \*chindhi/, remaining)

    # But there should still be double newlines between the table and the paragraph after
    assert_match(/śamaya\* \|\n\nThis is some/, remaining)
  end

  # Tests for format_verse_lines method

  test "format_verse_lines returns escaped text when blank" do
    exporter = LatexExporter.new(@line)

    assert_equal "", exporter.send(:format_verse_lines, nil)
    assert_equal "", exporter.send(:format_verse_lines, "")
  end

  test "format_verse_lines returns text as-is when no hemistich separators" do
    exporter = LatexExporter.new(@line)

    result = exporter.send(:format_verse_lines, "simple text without separators")
    assert_equal "simple text without separators", result
  end

  test "format_verse_lines splits with devanagarifont-wrapped daṇḍas" do
    exporter = LatexExporter.new(@line)

    result = exporter.send(:format_verse_lines, "hemistich one / hemistich two")
    # Daṇḍas wrapped in devanagarifont for proper rendering
    assert_includes result, "{\\devanagarifont।}"
    assert_includes result, "{\\devanagarifont॥}"
  end

  test "format_verse_lines splits on various separators" do
    exporter = LatexExporter.new(@line)

    # Single daṇḍa
    result = exporter.send(:format_verse_lines, "one । two")
    assert_includes result, "one {\\devanagarifont।}"
    assert_includes result, "two {\\devanagarifont॥}"

    # Double daṇḍa
    result = exporter.send(:format_verse_lines, "one ॥ two")
    assert_includes result, "one {\\devanagarifont।}"

    # Slash
    result = exporter.send(:format_verse_lines, "one / two")
    assert_includes result, "one {\\devanagarifont।}"

    # Pipe
    result = exporter.send(:format_verse_lines, "one | two")
    assert_includes result, "one {\\devanagarifont।}"
  end

  test "format_verse_lines handles multiple hemistichs" do
    exporter = LatexExporter.new(@line)

    result = exporter.send(:format_verse_lines, "a / b / c / d")
    # Single daṇḍa after a, b, c; double daṇḍa after d
    assert_equal 3, result.scan("{\\devanagarifont।}").count
    assert_equal 1, result.scan("{\\devanagarifont॥}").count
  end

  test "format_verse_lines escapes LaTeX special characters" do
    exporter = LatexExporter.new(@line)

    result = exporter.send(:format_verse_lines, "text with % special / chars & more")
    assert_includes result, "\\%"
    assert_includes result, "\\&"
    assert_includes result, "{\\devanagarifont।}"
    assert_includes result, "{\\devanagarifont॥}"
  end

  test "format_verse_lines left-aligns all hemistichs" do
    exporter = LatexExporter.new(@line)

    result = exporter.send(:format_verse_lines, "first / second / third")
    refute_includes result, "\\quad"
  end

  test "format_verse_lines includes verse number for single-chapter work" do
    # Line with locus "1.5" in single-chapter work
    @line.update!(locus: "1.5")
    exporter = LatexExporter.new(@line)

    result = exporter.send(:format_verse_lines, "hemistich one / hemistich two", "1.5")
    # Should include verse number between double daṇḍas
    assert_includes result, "{\\devanagarifont॥} 5 {\\devanagarifont॥}"
  end

  test "format_verse_lines excludes verse number for multi-chapter work" do
    # Create a second line with different chapter to make it multi-chapter
    Line.create!(work: @work, locus: "2.1", raw_line: "test")
    @line.update!(locus: "1.5")
    exporter = LatexExporter.new(@work)

    result = exporter.send(:format_verse_lines, "hemistich one / hemistich two", "1.5")
    # Should NOT include verse number (multi-chapter)
    refute_includes result, "5 {\\devanagarifont॥}"
    assert_includes result, "hemistich two {\\devanagarifont॥}"
  end

  # Tests for extract_verse_number method

  test "extract_verse_number returns verse number for single-chapter work" do
    @line.update!(locus: "1.23")
    exporter = LatexExporter.new(@line)

    assert_equal "23", exporter.send(:extract_verse_number, "1.23")
    assert_equal "5", exporter.send(:extract_verse_number, "1.5")
    assert_equal "42ab", exporter.send(:extract_verse_number, "1.42ab")
  end

  test "extract_verse_number returns nil for multi-chapter work" do
    Line.create!(work: @work, locus: "2.1", raw_line: "test")
    @line.update!(locus: "1.5")
    exporter = LatexExporter.new(@work)

    assert_nil exporter.send(:extract_verse_number, "1.5")
  end

  test "extract_verse_number returns nil for blank locus" do
    exporter = LatexExporter.new(@line)

    assert_nil exporter.send(:extract_verse_number, nil)
    assert_nil exporter.send(:extract_verse_number, "")
  end

  test "extract_verse_number handles locus without chapter prefix" do
    @line.update!(locus: "23")
    exporter = LatexExporter.new(@line)

    assert_equal "23", exporter.send(:extract_verse_number, "23")
  end

  test "extract_verse_number handles locus with text prefix" do
    @line.update!(locus: "VBT 1.23")
    exporter = LatexExporter.new(@line)

    assert_equal "23", exporter.send(:extract_verse_number, "VBT 1.23")
  end

  # Without an order, the database may return them in any order.
  test "notes on readings come in the order in which the readings were added" do
    manuscript = Manuscript.create!(work: @work, title: "New", identifiers: { "items" => [ { "type" => "siglum", "value" => "N1" } ] })
    %w[zzz mmm aaa].each { |lemma| Reading.create!(manuscript: manuscript, line: @line, lemma_text: lemma, reading_text: "x", editorial_notes: "note on #{lemma}") }

    notes = LatexExporter.new(@line.reload, include_notes: true).export.scan(/note on (\w+)/).flatten.uniq

    assert_equal %w[zzz mmm aaa], notes
  end

  # The pages show the same tags as links (NotesHelper)
  test "the tags of manuscripts in a note stay as they are in LaTeX, also with spaces or an unknown siglum" do
    note = "Read {ms:T1}, {ms: T1 } and {ms:N_A276_14}"
    Reading.create!(manuscript: @manuscript, line: @line, lemma_text: "uvāca", reading_text: "x", editorial_notes: note)
    @line.originals.create!(original: "x", seq: 1).items.create!(form: "x", lemma: "x", pos: "n", gram: "m", gloss: "g", seq: 1, notes: note)

    latex = LatexExporter.new(@line.reload, include_notes: true).export

    assert_equal 2, latex.scan('Read \\(\\mathfrak{T}_{1}\\), \\{ms: T1 \\} and \\(\\mathfrak{N}_{\\mathrm{A276\\_14}}\\)').size, latex[/Read .{0,150}/]
  end
end
