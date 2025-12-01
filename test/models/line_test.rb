require "test_helper"

class LineTest < ActiveSupport::TestCase
  setup do
    @work = works(:one)
  end

  # Tests for commentary? method
  test "commentary? returns true for commentary locus with colon" do
    line = Line.new(locus: "VSpkC 1.1:2", raw_line: "test", work: @work)
    assert line.commentary?
  end

  test "commentary? returns false for root text locus without colon" do
    line = Line.new(locus: "VSpk 1.1", raw_line: "test", work: @work)
    assert_not line.commentary?
  end

  test "commentary? returns false for blank locus" do
    line = Line.new(locus: nil, raw_line: "test", work: @work)
    assert_not line.commentary?
  end

  # Tests for root_locus method
  test "root_locus extracts root text reference from commentary" do
    line = Line.new(locus: "VSpkC 1.1:2", raw_line: "test", work: @work)
    assert_equal "VSpk 1.1", line.root_locus
  end

  test "root_locus handles multi-digit commentary indices" do
    line = Line.new(locus: "VSpkC 1.1:15", raw_line: "test", work: @work)
    assert_equal "VSpk 1.1", line.root_locus
  end

  test "root_locus handles different work abbreviations" do
    line = Line.new(locus: "AbhTsC 5.2:3", raw_line: "test", work: @work)
    assert_equal "AbhTs 5.2", line.root_locus
  end

  test "root_locus returns nil for non-commentary" do
    line = Line.new(locus: "VSpk 1.1", raw_line: "test", work: @work)
    assert_nil line.root_locus
  end

  test "root_locus returns nil for blank locus" do
    line = Line.new(locus: nil, raw_line: "test", work: @work)
    assert_nil line.root_locus
  end

  # Tests for commentary_index method
  test "commentary_index extracts index from commentary locus" do
    line = Line.new(locus: "VSpkC 1.1:2", raw_line: "test", work: @work)
    assert_equal 2, line.commentary_index
  end

  test "commentary_index handles multi-digit indices" do
    line = Line.new(locus: "VSpkC 1.1:15", raw_line: "test", work: @work)
    assert_equal 15, line.commentary_index
  end

  test "commentary_index returns nil for non-commentary" do
    line = Line.new(locus: "VSpk 1.1", raw_line: "test", work: @work)
    assert_nil line.commentary_index
  end

  test "commentary_index returns nil for blank locus" do
    line = Line.new(locus: nil, raw_line: "test", work: @work)
    assert_nil line.commentary_index
  end

  # Tests for work_abbreviation method
  test "work_abbreviation extracts abbreviation from root text locus" do
    line = Line.new(locus: "VSpk 1.1", raw_line: "test", work: @work)
    assert_equal "VSpk", line.work_abbreviation
  end

  test "work_abbreviation extracts abbreviation from commentary locus" do
    line = Line.new(locus: "VSpkC 1.1:2", raw_line: "test", work: @work)
    assert_equal "VSpkC", line.work_abbreviation
  end

  test "work_abbreviation handles different abbreviations" do
    line = Line.new(locus: "AbhTs 5.2", raw_line: "test", work: @work)
    assert_equal "AbhTs", line.work_abbreviation
  end

  test "work_abbreviation returns nil for blank locus" do
    line = Line.new(locus: nil, raw_line: "test", work: @work)
    assert_nil line.work_abbreviation
  end

  # Tests for verse_reference method
  test "verse_reference extracts reference from root text locus" do
    line = Line.new(locus: "VSpk 1.1", raw_line: "test", work: @work)
    assert_equal "1.1", line.verse_reference
  end

  test "verse_reference extracts full reference from commentary locus" do
    line = Line.new(locus: "VSpkC 1.1:2", raw_line: "test", work: @work)
    assert_equal "1.1:2", line.verse_reference
  end

  test "verse_reference handles different formats" do
    line = Line.new(locus: "AbhTs 5.2", raw_line: "test", work: @work)
    assert_equal "5.2", line.verse_reference
  end

  test "verse_reference returns nil for blank locus" do
    line = Line.new(locus: nil, raw_line: "test", work: @work)
    assert_nil line.verse_reference
  end

  # Tests for chapter method with commentary support
  test "chapter extracts chapter from commentary locus" do
    line = Line.new(locus: "VSpkC 1.1:2", raw_line: "test", work: @work)
    assert_equal 1, line.chapter
  end

  test "chapter extracts chapter from root text locus" do
    line = Line.new(locus: "VSpk 1.1", raw_line: "test", work: @work)
    assert_equal 1, line.chapter
  end

  test "chapter handles multi-digit chapters" do
    line = Line.new(locus: "AbhTs 15.23", raw_line: "test", work: @work)
    assert_equal 15, line.chapter
  end

  test "chapter returns nil for blank locus" do
    line = Line.new(locus: nil, raw_line: "test", work: @work)
    assert_nil line.chapter
  end

  # Tests for reading_variants method
  test "reading_variants groups readings into ReadingVariant objects" do
    line = lines(:one)
    variants = line.reading_variants

    assert_kind_of Array, variants
    assert variants.all? { |v| v.is_a?(ReadingVariant) }
  end

  test "reading_variants returns empty array for line with no readings" do
    line = lines(:two)
    assert_empty line.reading_variants
  end

  # Tests for variant_adopted? method
  test "variant_adopted? returns false when no variants adopted" do
    line = lines(:one)
    assert_not line.variant_adopted?("श्रुतं", "श्रुतम्")
  end

  test "variant_adopted? returns true for adopted variant" do
    line = lines(:one)
    line.adopt_variant!("श्रुतं", "श्रुतम्")
    assert line.variant_adopted?("श्रुतं", "श्रुतम्")
  end

  test "variant_adopted? returns false for non-adopted variant with same lemma" do
    line = lines(:one)
    line.adopt_variant!("श्रुतं", "श्रुतम्")
    assert_not line.variant_adopted?("श्रुतं", "श्रुतो")
  end

  # Tests for adopt_variant! method
  test "adopt_variant! sets the adopted reading for a lemma" do
    line = lines(:one)
    line.adopt_variant!("श्रुतं", "श्रुतम्")

    assert_equal "श्रुतम्", line.adopted_variants["श्रुतं"]
  end

  test "adopt_variant! replaces previously adopted reading for same lemma" do
    line = lines(:one)
    line.adopt_variant!("श्रुतं", "श्रुतम्")
    line.adopt_variant!("श्रुतं", "श्रुतो")

    assert_equal "श्रुतो", line.adopted_variants["श्रुतं"]
    assert_equal 1, line.adopted_variants.size
  end

  test "adopt_variant! allows multiple lemmas to have adopted variants" do
    line = lines(:one)
    line.adopt_variant!("श्रुतं", "श्रुतम्")
    line.adopt_variant!("देवी", "देव्या")

    assert_equal "श्रुतम्", line.adopted_variants["श्रुतं"]
    assert_equal "देव्या", line.adopted_variants["देवी"]
    assert_equal 2, line.adopted_variants.size
  end

  test "adopt_variant! persists to database" do
    line = lines(:one)
    line.adopt_variant!("श्रुतं", "श्रुतम्")

    line.reload
    assert_equal "श्रुतम्", line.adopted_variants["श्रुतं"]
  end

  # Tests for unadopt_variant! method
  test "unadopt_variant! removes adoption for a lemma" do
    line = lines(:one)
    line.adopt_variant!("श्रुतं", "श्रुतम्")
    line.unadopt_variant!("श्रुतं")

    assert_nil line.adopted_variants["श्रुतं"]
  end

  test "unadopt_variant! does nothing for non-adopted lemma" do
    line = lines(:one)
    line.unadopt_variant!("nonexistent")

    assert_empty line.adopted_variants
  end

  test "unadopt_variant! preserves other adoptions" do
    line = lines(:one)
    line.adopt_variant!("श्रुतं", "श्रुतम्")
    line.adopt_variant!("देवी", "देव्या")
    line.unadopt_variant!("श्रुतं")

    assert_nil line.adopted_variants["श्रुतं"]
    assert_equal "देव्या", line.adopted_variants["देवी"]
  end

  # Tests for adopted_reading_for method
  test "adopted_reading_for returns adopted reading text" do
    line = lines(:one)
    line.adopt_variant!("श्रुतं", "श्रुतम्")

    assert_equal "श्रुतम्", line.adopted_reading_for("श्रुतं")
  end

  test "adopted_reading_for returns nil for non-adopted lemma" do
    line = lines(:one)
    assert_nil line.adopted_reading_for("श्रुतं")
  end

  # Tests for adopted_reading_variants method
  test "adopted_reading_variants returns adopted variants" do
    line = lines(:one)
    line.adopt_variant!("श्रुतं", "श्रुतम्")

    adopted = line.adopted_reading_variants

    assert_equal 1, adopted.size
    assert_equal "श्रुतं", adopted.first.lemma_text
    assert_equal "श्रुतम्", adopted.first.reading_text
  end

  test "adopted_reading_variants returns empty array when none adopted" do
    line = lines(:one)
    assert_empty line.adopted_reading_variants
  end
end
