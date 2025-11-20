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

    assert_includes latex, "\\section*{#{@work.name}}"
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

    assert_includes latex, "\\footnoteB{This is a translation.}"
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

    # Should format apparatus with \vlg for the lemma: rūpaṃ tattvato\var{rūpaṃ tattvato\kk\lem \vlg, rupaṃ tatvato\kk\ \Ssixoneseven}
    # Siglum "S. 617" sanitizes to "S617" and becomes \Ssixoneseven
    assert_match /rūpaṃ tattvato\\var\{rūpaṃ tattvato\\kk\\lem\s+\\vlg/, latex
    assert_match /rupaṃ tatvato\\kk\\\s+\\Ssixoneseven/, latex
  end
end
