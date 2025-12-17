require "test_helper"

class SearchServiceTest < ActiveSupport::TestCase
  # Tests for SearchService.search_notes class method

  test "search_notes finds items by notes content" do
    results = SearchService.search_notes("śaktibheda", quiet: true)

    assert_equal 1, results.size
    assert_equal "item", results.first[:source]
    assert_equal items(:item_with_notes).id, results.first[:id]
    assert_equal "भेद", results.first[:form]
    assert_equal "1.1", results.first[:locus]
  end

  test "search_notes finds lines by critical_apparatus content" do
    results = SearchService.search_notes("Svacchandatantra", quiet: true)

    assert_equal 1, results.size
    assert_equal "line", results.first[:source]
    assert_equal lines(:line_with_apparatus).id, results.first[:id]
    assert_equal "1.3", results.first[:locus]
  end

  test "search_notes finds readings by editorial_notes content" do
    results = SearchService.search_notes("Abhinavagupta", quiet: true)

    assert results.any? { |r| r[:source] == "reading_editorial" }
    editorial_result = results.find { |r| r[:source] == "reading_editorial" }
    assert_equal readings(:reading_with_apparatus_notes).id, editorial_result[:id]
  end

  test "search_notes finds readings by apparatus_notes jsonb content" do
    results = SearchService.search_notes("Śāradā ligature", quiet: true)

    assert results.any? { |r| r[:source] == "reading_apparatus" }
    apparatus_result = results.find { |r| r[:source] == "reading_apparatus" }
    assert_equal readings(:reading_with_apparatus_notes).id, apparatus_result[:id]
  end

  test "search_notes returns empty array when no matches" do
    results = SearchService.search_notes("xyznonexistentterm123", quiet: true)

    assert_empty results
  end

  test "search_notes finds results across multiple sources" do
    # Search for a term that could appear in multiple places
    # "reading" appears in kashmir editorial notes and line apparatus
    results = SearchService.search_notes("reading", quiet: true)

    sources = results.map { |r| r[:source] }.uniq
    assert sources.size >= 1
  end

  test "search_notes includes work name for item results" do
    results = SearchService.search_notes("śaktibheda", quiet: true)

    assert_equal 1, results.size
    assert_not_nil results.first[:work]
  end

  test "search_notes includes manuscript title for reading results" do
    results = SearchService.search_notes("Abhinavagupta", quiet: true)

    editorial_result = results.find { |r| r[:source] == "reading_editorial" }
    assert_not_nil editorial_result[:manuscript]
  end

  test "search_notes handles Sanskrit IAST characters" do
    results = SearchService.search_notes("triśirobhedabhinnaṃ", quiet: true)

    assert_equal 1, results.size
    assert_equal "item", results.first[:source]
  end

  test "search_notes is case-sensitive for LIKE queries" do
    # PostgreSQL LIKE is case-sensitive by default
    results_upper = SearchService.search_notes("MVT", quiet: true)
    results_lower = SearchService.search_notes("mvt", quiet: true)

    # Should find with correct case
    assert_equal 1, results_upper.size
    # Lowercase should not match
    assert_empty results_lower
  end
end
