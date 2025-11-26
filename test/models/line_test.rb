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
end
