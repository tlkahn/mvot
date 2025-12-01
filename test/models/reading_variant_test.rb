require "test_helper"

class ReadingVariantTest < ActiveSupport::TestCase
  setup do
    @line = lines(:one)
    @orthographic = readings(:orthographic_variant)
    @kashmir_orthographic = readings(:kashmir_orthographic_variant)
    @nepal_different = readings(:nepal_different_variant)
    @different_lemma = readings(:different_lemma_reading)
    @corrected = readings(:corrected_reading)
  end

  # Tests for .group_readings class method
  test "group_readings groups readings by lemma_text and reading_text" do
    readings = [ @orthographic, @kashmir_orthographic, @nepal_different ]
    variants = ReadingVariant.group_readings(readings)

    # Should have 2 variants: one for श्रुतम् (2 witnesses) and one for श्रुतो (1 witness)
    assert_equal 2, variants.size

    srutam_variant = variants.find { |v| v.reading_text == "श्रुतम्" }
    sruto_variant = variants.find { |v| v.reading_text == "श्रुतो" }

    assert_not_nil srutam_variant
    assert_not_nil sruto_variant

    assert_equal 2, srutam_variant.readings.size
    assert_equal 1, sruto_variant.readings.size
  end

  test "group_readings handles single reading" do
    variants = ReadingVariant.group_readings([ @orthographic ])

    assert_equal 1, variants.size
    assert_equal 1, variants.first.readings.size
  end

  test "group_readings handles empty array" do
    variants = ReadingVariant.group_readings([])
    assert_empty variants
  end

  test "group_readings separates different lemmas" do
    readings = [ @orthographic, @different_lemma ]
    variants = ReadingVariant.group_readings(readings)

    assert_equal 2, variants.size
    lemma_texts = variants.map(&:lemma_text)
    assert_includes lemma_texts, "श्रुतं"
    assert_includes lemma_texts, "देवी"
  end

  test "group_readings accepts optional line parameter" do
    variants = ReadingVariant.group_readings([ @orthographic ], line: @line)

    assert_equal @line, variants.first.line
  end

  # Tests for instance methods
  test "key returns array of lemma_text and reading_text" do
    variant = ReadingVariant.new(
      lemma_text: "श्रुतं",
      reading_text: "श्रुतम्",
      readings: [ @orthographic ]
    )

    assert_equal [ "श्रुतं", "श्रुतम्" ], variant.key
  end

  test "first_reading returns first reading in group" do
    variant = ReadingVariant.new(
      lemma_text: "श्रुतं",
      reading_text: "श्रुतम्",
      readings: [ @orthographic, @kashmir_orthographic ]
    )

    assert_equal @orthographic, variant.first_reading
  end

  test "sigla returns all manuscript sigla" do
    variant = ReadingVariant.new(
      lemma_text: "श्रुतं",
      reading_text: "श्रुतम्",
      readings: [ @orthographic, @kashmir_orthographic ]
    )

    sigla = variant.sigla
    assert_equal 2, sigla.size
    assert_includes sigla, "S. 617"
    assert_includes sigla, "K1"
  end

  test "reading_ids returns all reading IDs" do
    variant = ReadingVariant.new(
      lemma_text: "श्रुतं",
      reading_text: "श्रुतम्",
      readings: [ @orthographic, @kashmir_orthographic ]
    )

    ids = variant.reading_ids
    assert_equal 2, ids.size
    assert_includes ids, @orthographic.id
    assert_includes ids, @kashmir_orthographic.id
  end

  test "certainty_symbol delegates to first reading" do
    variant = ReadingVariant.new(
      lemma_text: "श्रुतं",
      reading_text: "श्रुतम्",
      readings: [ @orthographic ]
    )

    assert_equal "", variant.certainty_symbol  # certain = empty string
  end

  test "certainty_symbol shows uncertain marker" do
    variant = ReadingVariant.new(
      lemma_text: "श्रुतं",
      reading_text: "श्रुतो",
      readings: [ @nepal_different ]
    )

    assert_equal "(?!)", variant.certainty_symbol  # uncertain
  end

  test "editorial_notes combines notes from all readings" do
    variant = ReadingVariant.new(
      lemma_text: "श्रुतं",
      reading_text: "श्रुतम्",
      readings: [ @orthographic, @kashmir_orthographic ]
    )

    notes = variant.editorial_notes
    # orthographic has no notes, kashmir has notes
    assert_includes notes, "Kashmir witness confirms this reading"
  end

  test "editorial_notes joins multiple notes with separator" do
    # Create variant with two readings that have notes
    variant = ReadingVariant.new(
      lemma_text: "श्रुतं",
      reading_text: "श्रुतो",
      readings: [ @kashmir_orthographic, @nepal_different ]  # both have notes
    )

    notes = variant.editorial_notes
    assert_includes notes, "---"  # separator between notes
  end

  test "editorial_notes handles empty notes" do
    variant = ReadingVariant.new(
      lemma_text: "श्रुतं",
      reading_text: "श्रुतम्",
      readings: [ @orthographic ]  # no editorial notes
    )

    assert_equal "", variant.editorial_notes
  end

  test "witness_count returns number of readings" do
    variant = ReadingVariant.new(
      lemma_text: "श्रुतं",
      reading_text: "श्रुतम्",
      readings: [ @orthographic, @kashmir_orthographic ]
    )

    assert_equal 2, variant.witness_count
  end

  test "lemma_occurrence delegates to first reading" do
    variant = ReadingVariant.new(
      lemma_text: "श्रुतं",
      reading_text: "श्रुतम्",
      readings: [ @orthographic ]
    )

    assert_nil variant.lemma_occurrence  # fixture has nil lemma_occurrence
  end

  # Tests for equality
  test "equality based on key" do
    variant1 = ReadingVariant.new(
      lemma_text: "श्रुतं",
      reading_text: "श्रुतम्",
      readings: [ @orthographic ]
    )

    variant2 = ReadingVariant.new(
      lemma_text: "श्रुतं",
      reading_text: "श्रुतम्",
      readings: [ @kashmir_orthographic ]  # different reading, same key
    )

    assert_equal variant1, variant2
  end

  test "inequality for different keys" do
    variant1 = ReadingVariant.new(
      lemma_text: "श्रुतं",
      reading_text: "श्रुतम्",
      readings: [ @orthographic ]
    )

    variant2 = ReadingVariant.new(
      lemma_text: "श्रुतं",
      reading_text: "श्रुतो",
      readings: [ @nepal_different ]
    )

    assert_not_equal variant1, variant2
  end

  test "hash equality for same key" do
    variant1 = ReadingVariant.new(
      lemma_text: "श्रुतं",
      reading_text: "श्रुतम्",
      readings: [ @orthographic ]
    )

    variant2 = ReadingVariant.new(
      lemma_text: "श्रुतं",
      reading_text: "श्रुतम्",
      readings: [ @kashmir_orthographic ]
    )

    assert_equal variant1.hash, variant2.hash
  end

  # Tests for line association
  test "line is inferred from readings if not provided" do
    variant = ReadingVariant.new(
      lemma_text: "श्रुतं",
      reading_text: "श्रुतम्",
      readings: [ @orthographic ]
    )

    assert_equal @line, variant.line
  end

  test "line can be explicitly set" do
    other_line = lines(:two)
    variant = ReadingVariant.new(
      lemma_text: "श्रुतं",
      reading_text: "श्रुतम्",
      readings: [ @orthographic ],
      line: other_line
    )

    assert_equal other_line, variant.line
  end

  # Tests for adopted? method
  test "adopted? returns false when line has no adoption data" do
    variant = ReadingVariant.new(
      lemma_text: "श्रुतं",
      reading_text: "श्रुतम्",
      readings: [ @orthographic ],
      line: @line
    )

    assert_not variant.adopted?
  end

  test "adopted? returns true when variant is adopted on line" do
    @line.adopt_variant!("श्रुतं", "श्रुतम्")

    variant = ReadingVariant.new(
      lemma_text: "श्रुतं",
      reading_text: "श्रुतम्",
      readings: [ @orthographic ],
      line: @line
    )

    assert variant.adopted?
  end

  test "adopted? returns false for different reading of same lemma" do
    @line.adopt_variant!("श्रुतं", "श्रुतम्")

    variant = ReadingVariant.new(
      lemma_text: "श्रुतं",
      reading_text: "श्रुतो",  # different reading
      readings: [ @nepal_different ],
      line: @line
    )

    assert_not variant.adopted?
  end

  test "adopted? returns false when line is nil" do
    variant = ReadingVariant.new(
      lemma_text: "श्रुतं",
      reading_text: "श्रुतम्",
      readings: []
    )

    assert_not variant.adopted?
  end
end
