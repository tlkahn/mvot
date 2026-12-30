require "test_helper"

class SkimNotesImporterTest < ActiveSupport::TestCase
  def setup
    @work = works(:one)
    @manuscript = manuscripts(:vijnanabhairava_manuscript)
    @line_one = lines(:one)
    @line_two = lines(:two)

    # Create a unique temp directory for test XML files (to avoid parallel test conflicts)
    @temp_dir = Rails.root.join("tmp", "test", "skim_notes_import_#{Process.pid}_#{rand(10000)}")
    FileUtils.mkdir_p(@temp_dir)
  end

  def teardown
    # Clean up test files
    FileUtils.rm_rf(@temp_dir)
  end

  # Test: parse_loc method
  test "parse_loc parses simple chapter.verse format" do
    importer = create_importer

    result = importer.send(:parse_loc, "1.10")
    assert_equal({ chapter: 1, verse: 10, pada: nil }, result)
  end

  test "parse_loc parses chapter.verse with pada" do
    importer = create_importer

    result = importer.send(:parse_loc, "1.10c")
    assert_equal({ chapter: 1, verse: 10, pada: "c" }, result)
  end

  test "parse_loc parses chapter.verse with multiple padas" do
    importer = create_importer

    result = importer.send(:parse_loc, "1.10cd")
    assert_equal({ chapter: 1, verse: 10, pada: "cd" }, result)
  end

  test "parse_loc handles numeric input from YAML (Float 1.1 -> '1.10')" do
    importer = create_importer

    # YAML may parse "1.10" as Float 1.1
    result = importer.send(:parse_loc, 1.1)
    assert_equal({ chapter: 1, verse: 1, pada: nil }, result)
  end

  test "parse_loc returns nil for invalid format" do
    importer = create_importer

    assert_nil importer.send(:parse_loc, "invalid")
    assert_nil importer.send(:parse_loc, "1")
    assert_nil importer.send(:parse_loc, "1.")
  end

  # Test: parse_locus method
  test "parse_locus parses locus with work abbreviation" do
    importer = create_importer

    result = importer.send(:parse_locus, "VBT 1.10")
    assert_equal({ chapter: 1, verse: 10, pada: nil }, result)
  end

  test "parse_locus parses locus with pada" do
    importer = create_importer

    result = importer.send(:parse_locus, "VBT 1.10c")
    assert_equal({ chapter: 1, verse: 10, pada: "c" }, result)
  end

  test "parse_locus returns nil for blank input" do
    importer = create_importer

    assert_nil importer.send(:parse_locus, nil)
    assert_nil importer.send(:parse_locus, "")
  end

  # Test: parse_bounds_to_point method
  test "parse_bounds_to_point extracts point coordinates from bounds string" do
    importer = create_importer

    bounds = "{{449, 217}, {90, 56}}"
    result = importer.send(:parse_bounds_to_point, bounds)

    # Expected: [x, y + height] = [449, 217 + 56] = [449, 273]
    assert_equal [ 449.0, 273.0 ], result
  end

  test "parse_bounds_to_point handles decimal coordinates" do
    importer = create_importer

    bounds = "{{449.5, 217.3}, {90.2, 56.8}}"
    result = importer.send(:parse_bounds_to_point, bounds)

    # Expected: [449.5, 217.3 + 56.8] = [449.5, 274.1]
    assert_equal [ 449.5, 274.1 ], result
  end

  test "parse_bounds_to_point returns nil for invalid bounds" do
    importer = create_importer

    assert_nil importer.send(:parse_bounds_to_point, "invalid")
    assert_nil importer.send(:parse_bounds_to_point, "{{449, 217}}")
  end

  # Test: build_skim_url method
  test "build_skim_url creates URL with page number" do
    importer = create_importer

    url = importer.send(:build_skim_url, "/path/to/file.pdf", 5, nil)

    # Page index 5 (0-based) should convert to page 6 (1-based)
    assert_equal "skim:///path/to/file.pdf#page=6", url
  end

  test "build_skim_url creates URL with page and point" do
    importer = create_importer

    url = importer.send(:build_skim_url, "/path/to/file.pdf", 5, [ 449.5, 273.7 ])

    # Page index 5 -> page 6, coordinates rounded to integers
    assert_equal "skim:///path/to/file.pdf#page=6&point=449,273", url
  end

  test "build_skim_url handles nil page index" do
    importer = create_importer

    url = importer.send(:build_skim_url, "/path/to/file.pdf", nil, nil)

    assert_equal "skim:///path/to/file.pdf", url
  end

  # Test: parse_contents method
  test "parse_contents extracts YAML frontmatter and editorial notes" do
    importer = create_importer

    contents = <<~CONTENTS
      ---
      loc: 1.1
      lemma: test
      var: variant
      ---
      These are editorial notes.
    CONTENTS

    frontmatter, editorial_notes, error = importer.send(:parse_contents, contents)

    # Note: auto_quote_yaml_values quotes all values, so "1.1" becomes String "1.1"
    assert_equal({ "loc" => "1.1", "lemma" => "test", "var" => "variant" }, frontmatter)
    assert_equal "These are editorial notes.", editorial_notes
    assert_nil error
  end

  test "parse_contents handles frontmatter without editorial notes" do
    importer = create_importer

    contents = <<~CONTENTS
      ---
      loc: 1.1
      lemma: test
      var: variant
      ---
    CONTENTS

    frontmatter, editorial_notes, error = importer.send(:parse_contents, contents)

    # Note: auto_quote_yaml_values quotes all values, so "1.1" becomes String "1.1"
    assert_equal({ "loc" => "1.1", "lemma" => "test", "var" => "variant" }, frontmatter)
    assert_equal "", editorial_notes
    assert_nil error
  end

  test "parse_contents returns error for truly invalid YAML structure" do
    importer = create_importer

    # Use invalid YAML that can't be fixed by quoting (nested structure error)
    contents = <<~CONTENTS
      ---
      loc: 1.1
      lemma:
        - item1
        item2
      ---
    CONTENTS

    frontmatter, editorial_notes, error = importer.send(:parse_contents, contents)

    assert_nil frontmatter
    assert_nil editorial_notes
    assert_match(/YAML parsing error/, error)
  end

  test "parse_contents returns nil for empty content" do
    importer = create_importer

    contents = ""

    frontmatter, editorial_notes, error = importer.send(:parse_contents, contents)

    assert_nil frontmatter
    assert_nil editorial_notes
    assert_nil error
  end

  test "parse_contents returns nil for content without frontmatter" do
    importer = create_importer

    contents = "Just plain text without frontmatter"

    frontmatter, editorial_notes, error = importer.send(:parse_contents, contents)

    assert_nil frontmatter
    assert_nil editorial_notes
    assert_nil error
  end

  test "parse_contents handles Sanskrit text with YAML reserved word 'na'" do
    importer = create_importer

    contents = <<~CONTENTS
      ---
      loc: 1.3a
      lemma: kiṃ vā navātmabhedena
      var: kiṃ na vātmakabhāvena
      ---
    CONTENTS

    frontmatter, editorial_notes, error = importer.send(:parse_contents, contents)

    assert_nil error, "Should not have YAML parsing error"
    assert_equal "kiṃ vā navātmabhedena", frontmatter["lemma"]
    assert_equal "kiṃ na vātmakabhāvena", frontmatter["var"]
    assert_equal "", editorial_notes
  end

  test "parse_contents handles Sanskrit text with YAML reserved word 'no'" do
    importer = create_importer

    contents = <<~CONTENTS
      ---
      loc: 1.1
      lemma: test lemma
      var: no variant text
      ---
    CONTENTS

    frontmatter, editorial_notes, error = importer.send(:parse_contents, contents)

    assert_nil error, "Should not have YAML parsing error"
    assert_equal "no variant text", frontmatter["var"]
  end

  test "parse_contents handles Sanskrit text with YAML reserved word 'yes'" do
    importer = create_importer

    contents = <<~CONTENTS
      ---
      loc: 1.1
      lemma: yes this is text
      var: variant
      ---
    CONTENTS

    frontmatter, editorial_notes, error = importer.send(:parse_contents, contents)

    assert_nil error, "Should not have YAML parsing error"
    assert_equal "yes this is text", frontmatter["lemma"]
  end

  test "parse_contents handles Sanskrit text with YAML reserved words 'true' and 'false'" do
    importer = create_importer

    contents = <<~CONTENTS
      ---
      loc: 1.1
      lemma: true wisdom
      var: false understanding
      ---
    CONTENTS

    frontmatter, editorial_notes, error = importer.send(:parse_contents, contents)

    assert_nil error, "Should not have YAML parsing error"
    assert_equal "true wisdom", frontmatter["lemma"]
    assert_equal "false understanding", frontmatter["var"]
  end

  test "parse_contents handles Sanskrit text with YAML reserved words 'on' and 'off'" do
    importer = create_importer

    contents = <<~CONTENTS
      ---
      loc: 1.1
      lemma: on the path
      var: off the beaten track
      ---
    CONTENTS

    frontmatter, editorial_notes, error = importer.send(:parse_contents, contents)

    assert_nil error, "Should not have YAML parsing error"
    assert_equal "on the path", frontmatter["lemma"]
    assert_equal "off the beaten track", frontmatter["var"]
  end

  test "parse_contents preserves already quoted YAML values" do
    importer = create_importer

    contents = <<~CONTENTS
      ---
      loc: "1.3a"
      lemma: "kiṃ vā navātmabhedena"
      var: "kiṃ na vātmakabhāvena"
      ---
    CONTENTS

    frontmatter, editorial_notes, error = importer.send(:parse_contents, contents)

    assert_nil error, "Should not have YAML parsing error"
    assert_equal "kiṃ vā navātmabhedena", frontmatter["lemma"]
    assert_equal "kiṃ na vātmakabhāvena", frontmatter["var"]
  end

  # Test: auto_quote_yaml_values method
  test "auto_quote_yaml_values quotes unquoted values" do
    importer = create_importer

    yaml_text = <<~YAML
      loc: 1.3a
      lemma: kiṃ vā navātmabhedena
      var: kiṃ na vātmakabhāvena
    YAML

    quoted = importer.send(:auto_quote_yaml_values, yaml_text)

    expected = <<~YAML
      loc: "1.3a"
      lemma: "kiṃ vā navātmabhedena"
      var: "kiṃ na vātmakabhāvena"
    YAML

    assert_equal expected, quoted
  end

  test "auto_quote_yaml_values preserves already quoted values" do
    importer = create_importer

    yaml_text = <<~YAML
      loc: "1.3a"
      lemma: "kiṃ vā navātmabhedena"
      var: "kiṃ na vātmakabhāvena"
    YAML

    quoted = importer.send(:auto_quote_yaml_values, yaml_text)

    # Should remain unchanged
    assert_equal yaml_text, quoted
  end

  test "auto_quote_yaml_values handles mixed quoted and unquoted values" do
    importer = create_importer

    yaml_text = <<~YAML
      loc: "1.3a"
      lemma: kiṃ vā navātmabhedena
      var: "kiṃ na vātmakabhāvena"
    YAML

    quoted = importer.send(:auto_quote_yaml_values, yaml_text)

    expected = <<~YAML
      loc: "1.3a"
      lemma: "kiṃ vā navātmabhedena"
      var: "kiṃ na vātmakabhāvena"
    YAML

    assert_equal expected, quoted
  end

  # Test: extract_color method
  test "extract_color extracts RGBA color array from dict" do
    importer = create_importer

    xml = <<~XML
      <dict>
        <key>color</key>
        <array>
          <real>1.0</real>
          <real>0.0</real>
          <real>1.0</real>
          <real>1.0</real>
        </array>
      </dict>
    XML

    doc = REXML::Document.new(xml)
    dict = doc.root

    color = importer.send(:extract_color, dict)

    assert_equal [ 1.0, 0.0, 1.0, 1.0 ], color
  end

  test "extract_color returns nil for missing color key" do
    importer = create_importer

    xml = <<~XML
      <dict>
        <key>other_key</key>
        <string>value</string>
      </dict>
    XML

    doc = REXML::Document.new(xml)
    dict = doc.root

    color = importer.send(:extract_color, dict)

    assert_nil color
  end

  # Test: extract_string_value method
  test "extract_string_value extracts string value from dict" do
    importer = create_importer

    xml = <<~XML
      <dict>
        <key>contents</key>
        <string>test content</string>
      </dict>
    XML

    doc = REXML::Document.new(xml)
    dict = doc.root

    value = importer.send(:extract_string_value, dict, "contents")

    assert_equal "test content", value
  end

  test "extract_string_value returns nil for missing key" do
    importer = create_importer

    xml = <<~XML
      <dict>
        <key>other_key</key>
        <string>value</string>
      </dict>
    XML

    doc = REXML::Document.new(xml)
    dict = doc.root

    value = importer.send(:extract_string_value, dict, "contents")

    assert_nil value
  end

  # Test: extract_integer_value method
  test "extract_integer_value extracts integer value from dict" do
    importer = create_importer

    xml = <<~XML
      <dict>
        <key>pageIndex</key>
        <integer>5</integer>
      </dict>
    XML

    doc = REXML::Document.new(xml)
    dict = doc.root

    value = importer.send(:extract_integer_value, dict, "pageIndex")

    assert_equal 5, value
  end

  test "extract_integer_value returns nil for missing key" do
    importer = create_importer

    xml = <<~XML
      <dict>
        <key>other_key</key>
        <integer>10</integer>
      </dict>
    XML

    doc = REXML::Document.new(xml)
    dict = doc.root

    value = importer.send(:extract_integer_value, dict, "pageIndex")

    assert_nil value
  end

  # Test: build_reading_attributes method
  test "build_reading_attributes creates attributes hash with required fields" do
    importer = create_importer_with_prerequisites

    frontmatter = {
      "loc" => "1.1",
      "lemma" => "test_lemma",
      "var" => "test_variant"
    }

    attrs = importer.send(:build_reading_attributes, frontmatter, "", nil, nil)

    assert_equal @manuscript.id, attrs[:manuscript_id]
    assert_equal @line_one.id, attrs[:line_id]
    assert_equal "test_lemma", attrs[:lemma_text]
    assert_equal "test_variant", attrs[:reading_text]
    assert_equal "certain", attrs[:certainty]
    assert_equal "primary", attrs[:witness_type]
  end

  test "build_reading_attributes accepts 'variant' field name" do
    importer = create_importer_with_prerequisites

    frontmatter = {
      "loc" => "1.1",
      "lemma" => "test_lemma",
      "variant" => "test_variant"
    }

    attrs = importer.send(:build_reading_attributes, frontmatter, "", nil, nil)

    assert_equal "test_variant", attrs[:reading_text]
  end

  test "build_reading_attributes accepts 'reading' field name" do
    importer = create_importer_with_prerequisites

    frontmatter = {
      "loc" => "1.1",
      "lemma" => "test_lemma",
      "reading" => "test_reading"
    }

    attrs = importer.send(:build_reading_attributes, frontmatter, "", nil, nil)

    assert_equal "test_reading", attrs[:reading_text]
  end

  test "build_reading_attributes includes optional fields" do
    importer = create_importer_with_prerequisites

    frontmatter = {
      "loc" => "1.1",
      "lemma" => "test_lemma",
      "var" => "test_variant",
      "folio" => "5r",
      "certainty" => "uncertain",
      "witness_type" => "secondary",
      "lemma_occurrence" => 2
    }

    attrs = importer.send(:build_reading_attributes, frontmatter, "notes", nil, nil)

    assert_equal "5r", attrs[:folio_reference]
    assert_equal "uncertain", attrs[:certainty]
    assert_equal "secondary", attrs[:witness_type]
    assert_equal 2, attrs[:lemma_occurrence]
    assert_equal "notes", attrs[:editorial_notes]
  end

  test "build_reading_attributes returns nil for missing loc" do
    importer = create_importer_with_prerequisites

    frontmatter = {
      "lemma" => "test_lemma",
      "var" => "test_variant"
    }

    attrs = importer.send(:build_reading_attributes, frontmatter, "", nil, nil)

    assert_nil attrs
  end

  test "build_reading_attributes returns nil for missing lemma" do
    importer = create_importer_with_prerequisites

    frontmatter = {
      "loc" => "1.1",
      "var" => "test_variant"
    }

    attrs = importer.send(:build_reading_attributes, frontmatter, "", nil, nil)

    assert_nil attrs
  end

  test "build_reading_attributes returns nil for missing variant" do
    importer = create_importer_with_prerequisites

    frontmatter = {
      "loc" => "1.1",
      "lemma" => "test_lemma"
    }

    attrs = importer.send(:build_reading_attributes, frontmatter, "", nil, nil)

    assert_nil attrs
  end

  test "build_reading_attributes stores extra metadata in collation_data" do
    importer = create_importer_with_prerequisites

    frontmatter = {
      "loc" => "1.1",
      "lemma" => "test_lemma",
      "var" => "test_variant",
      "custom_field" => "custom_value",
      "another_field" => 123
    }

    attrs = importer.send(:build_reading_attributes, frontmatter, "", nil, nil)

    assert_equal({ "custom_field" => "custom_value", "another_field" => 123 }, attrs[:collation_data])
  end

  test "find_line_by_loc falls back to verse-level match when pada not found" do
    importer = create_importer_with_prerequisites

    # The fixture has "1.1" but we're searching for "1.1d" (with pada)
    # It should fall back to matching just "1.1" without the pada
    line = importer.send(:find_line_by_loc, "1.1d")

    assert_not_nil line
    assert_equal @line_one.id, line.id
    assert_equal "1.1", line.locus
  end

  test "find_line_by_loc prefers the half-verse that has the pada, in any order of the lines" do
    importer = create_importer_with_prerequisites
    half7 = create_verse_line("VBT 1.7ab")
    verse7 = create_verse_line("VBT 1.7")
    verse8 = create_verse_line("VBT 1.8")
    half8 = create_verse_line("VBT 1.8ab")
    verse9 = create_verse_line("VBT 1.9")

    { "1.7ab" => half7, "1.7a" => half7, "1.7b" => half7,
      "1.7" => verse7, "1.7c" => verse7, "1.7d" => verse7, "1.7cd" => verse7,
      "1.8a" => half8, "1.8" => verse8, "1.8c" => verse8,
      "1.9a" => verse9, "1.9c" => verse9 }.each do |loc, line|
      assert_equal line, importer.send(:find_line_by_loc, loc), loc
    end
  end

  test "find_line_by_loc finds a line by its anchor with and without a locus" do
    importer = create_importer_with_prerequisites
    anchor = { "prev" => "VBT 1.6", "next" => "VBT 1.7", "gap_count" => 2 }
    half = create_verse_line("VBT 1.7ab", "anchor" => anchor.merge("gap_index" => 1))
    speaker = create_verse_line(nil, "anchor" => anchor.merge("gap_index" => 2))

    assert_equal half, importer.send(:find_line_by_loc, "VBT 1.6–VBT 1.7 [1/2]")
    assert_equal speaker, importer.send(:find_line_by_loc, "VBT 1.6–VBT 1.7 [2/2]")
    assert_nil importer.send(:find_line_by_loc, "VBT 1.6–VBT 1.7 [3/3]")
  end

  # Test: validate_prerequisites! method
  test "validate_prerequisites! raises error for non-existent XML file" do
    xml_path = @temp_dir.join("nonexistent.xml")
    importer = SkimNotesImporter.new(xml_path.to_s, manuscript_id: @manuscript.id)

    error = assert_raises(RuntimeError) do
      importer.send(:validate_prerequisites!)
    end

    assert_match(/XML file not found/, error.message)
  end

  test "validate_prerequisites! raises error for non-existent manuscript" do
    xml_path = create_test_xml_file("test.xml", minimal_xml)
    importer = SkimNotesImporter.new(xml_path, manuscript_id: 999999)

    error = assert_raises(RuntimeError) do
      importer.send(:validate_prerequisites!)
    end

    assert_match(/Manuscript with ID 999999 not found/, error.message)
  end

  test "validate_prerequisites! uses manuscript work when work_id not specified" do
    # Test that the service properly uses the manuscript's work when work_id is not specified
    xml_path = create_test_xml_file("test.xml", minimal_xml)
    importer = SkimNotesImporter.new(xml_path, manuscript_id: @manuscript.id, work_id: nil)

    # Should not raise an error since manuscript has a work
    assert_nothing_raised do
      importer.send(:validate_prerequisites!)
    end
  end

  # Test: full import with dry_run
  test "import! processes valid annotations in dry_run mode" do
    xml_content = create_full_xml_with_annotations([
      {
        color: [ 1.0, 0.0, 1.0, 1.0 ], # magenta
        contents: <<~CONTENTS
          ---
          loc: 1.1
          lemma: test_lemma
          var: test_variant
          ---
        CONTENTS
      }
    ])

    xml_path = create_test_xml_file("test.xml", xml_content)
    importer = SkimNotesImporter.new(xml_path, manuscript_id: @manuscript.id, dry_run: true)

    stats = importer.import!

    assert_equal 1, stats[:total_annotations]
    assert_equal 1, stats[:variant_annotations]
    assert_equal 1, stats[:processed]
    assert_equal 0, stats[:created]
    assert_equal 0, stats[:errors]
  end

  test "import! skips non-magenta annotations" do
    xml_content = create_full_xml_with_annotations([
      {
        color: [ 1.0, 0.0, 0.0, 1.0 ], # red (not magenta)
        contents: <<~CONTENTS
          ---
          loc: 1.1
          lemma: test_lemma
          var: test_variant
          ---
        CONTENTS
      }
    ])

    xml_path = create_test_xml_file("test.xml", xml_content)
    importer = SkimNotesImporter.new(xml_path, manuscript_id: @manuscript.id, dry_run: true)

    stats = importer.import!

    assert_equal 1, stats[:total_annotations]
    assert_equal 0, stats[:variant_annotations]
    assert_equal 0, stats[:processed]
  end

  test "import! skips annotations with empty contents" do
    xml_content = create_full_xml_with_annotations([
      {
        color: [ 1.0, 0.0, 1.0, 1.0 ],
        contents: ""
      }
    ])

    xml_path = create_test_xml_file("test.xml", xml_content)
    importer = SkimNotesImporter.new(xml_path, manuscript_id: @manuscript.id, dry_run: true)

    stats = importer.import!

    assert_equal 1, stats[:total_annotations]
    assert_equal 1, stats[:variant_annotations]
    assert_equal 0, stats[:processed]
    assert_equal 1, stats[:skipped]
  end

  test "import! skips annotations without frontmatter" do
    xml_content = create_full_xml_with_annotations([
      {
        color: [ 1.0, 0.0, 1.0, 1.0 ],
        contents: "Just plain text"
      }
    ])

    xml_path = create_test_xml_file("test.xml", xml_content)
    importer = SkimNotesImporter.new(xml_path, manuscript_id: @manuscript.id, dry_run: true)

    stats = importer.import!

    assert_equal 1, stats[:total_annotations]
    assert_equal 1, stats[:variant_annotations]
    assert_equal 0, stats[:processed]
    assert_equal 1, stats[:skipped]
  end

  test "import! counts YAML parsing errors as errors" do
    xml_content = create_full_xml_with_annotations([
      {
        color: [ 1.0, 0.0, 1.0, 1.0 ],
        contents: <<~CONTENTS
          ---
          loc: 1.1
          lemma:
            - item1
            item2
          ---
        CONTENTS
      }
    ])

    xml_path = create_test_xml_file("test.xml", xml_content)
    importer = SkimNotesImporter.new(xml_path, manuscript_id: @manuscript.id, dry_run: true)

    stats = importer.import!

    assert_equal 1, stats[:total_annotations]
    assert_equal 1, stats[:variant_annotations]
    assert_equal 0, stats[:processed]
    assert_equal 0, stats[:skipped]
    assert_equal 1, stats[:errors]
  end

  # Test: create_reading (live import)
  test "import! creates Reading records when not in dry_run mode" do
    xml_content = create_full_xml_with_annotations([
      {
        color: [ 1.0, 0.0, 1.0, 1.0 ],
        contents: <<~CONTENTS
          ---
          loc: 1.1
          lemma: test_lemma
          var: test_variant
          folio: 5r
          ---
          Editorial notes here.
        CONTENTS
      }
    ])

    xml_path = create_test_xml_file("test.xml", xml_content)
    importer = SkimNotesImporter.new(xml_path, manuscript_id: @manuscript.id, dry_run: false)

    assert_difference "Reading.count", 1 do
      stats = importer.import!

      assert_equal 1, stats[:created]
      assert_equal 0, stats[:errors]
    end

    reading = Reading.last
    assert_equal @manuscript.id, reading.manuscript_id
    assert_equal @line_one.id, reading.line_id
    assert_equal "test_lemma", reading.lemma_text
    assert_equal "test_variant", reading.reading_text
    assert_equal "5r", reading.folio_reference
    assert_equal "Editorial notes here.", reading.editorial_notes
  end

  test "import! creates Reading with Sanskrit text containing YAML reserved word 'na'" do
    xml_content = create_full_xml_with_annotations([
      {
        color: [ 1.0, 0.0, 1.0, 1.0 ],
        contents: <<~CONTENTS
          ---
          loc: 1.1
          lemma: kiṃ vā navātmabhedena
          var: kiṃ na vātmakabhāvena
          folio: 2r
          ---
          Variant reading with 'na' at the beginning.
        CONTENTS
      }
    ])

    xml_path = create_test_xml_file("test.xml", xml_content)
    importer = SkimNotesImporter.new(xml_path, manuscript_id: @manuscript.id, dry_run: false)

    assert_difference "Reading.count", 1 do
      stats = importer.import!

      assert_equal 1, stats[:created]
      assert_equal 0, stats[:errors], "Should not have errors when parsing Sanskrit text with 'na'"
    end

    reading = Reading.last
    assert_equal "kiṃ vā navātmabhedena", reading.lemma_text
    assert_equal "kiṃ na vātmakabhāvena", reading.reading_text
    assert_equal "2r", reading.folio_reference
    assert_equal "Variant reading with 'na' at the beginning.", reading.editorial_notes
  end

  test "import! creates Reading with Sanskrit text containing multiple YAML reserved words" do
    xml_content = create_full_xml_with_annotations([
      {
        color: [ 1.0, 0.0, 1.0, 1.0 ],
        contents: <<~CONTENTS
          ---
          loc: 1.1
          lemma: yes true wisdom
          var: no false understanding
          ---
        CONTENTS
      }
    ])

    xml_path = create_test_xml_file("test.xml", xml_content)
    importer = SkimNotesImporter.new(xml_path, manuscript_id: @manuscript.id, dry_run: false)

    assert_difference "Reading.count", 1 do
      stats = importer.import!

      assert_equal 1, stats[:created]
      assert_equal 0, stats[:errors], "Should handle multiple YAML reserved words"
    end

    reading = Reading.last
    assert_equal "yes true wisdom", reading.lemma_text
    assert_equal "no false understanding", reading.reading_text
  end

  private

  def create_importer(xml_path: nil, **options)
    path = xml_path || create_test_xml_file("test.xml", minimal_xml)
    SkimNotesImporter.new(
      path,
      manuscript_id: @manuscript.id,
      **options
    )
  end

  def create_verse_line(locus, meta = {})
    line = @work.lines.new(locus: locus, raw_line: "किं वा", meta: meta)
    line.skip_iast_sync = true
    line.save!
    line
  end

  def create_importer_with_prerequisites(xml_path: nil, **options)
    importer = create_importer(xml_path: xml_path, **options)
    importer.send(:validate_prerequisites!)
    importer
  end

  def create_test_xml_file(filename, content)
    path = @temp_dir.join(filename)
    File.write(path, content)
    path.to_s
  end

  def minimal_xml
    <<~XML
      <?xml version="1.0" encoding="UTF-8"?>
      <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
      <plist version="1.0">
      <array>
      </array>
      </plist>
    XML
  end

  def create_full_xml_with_annotations(annotations)
    dicts = annotations.map do |annotation|
      color_array = annotation[:color].map { |c| "<real>#{c}</real>" }.join("\n    ")
      # XML-escape the contents to handle special characters like [], <, >, &, etc.
      escaped_contents = CGI.escapeHTML(annotation[:contents].to_s)
      <<~DICT
        <dict>
          <key>color</key>
          <array>
            #{color_array}
          </array>
          <key>contents</key>
          <string>#{escaped_contents}</string>
          <key>pageIndex</key>
          <integer>#{annotation[:pageIndex] || 0}</integer>
          <key>bounds</key>
          <string>#{annotation[:bounds] || "{{0, 0}, {100, 50}}"}</string>
        </dict>
      DICT
    end.join("\n")

    <<~XML
      <?xml version="1.0" encoding="UTF-8"?>
      <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
      <plist version="1.0">
      <array>
        #{dicts}
      </array>
      </plist>
    XML
  end
end
