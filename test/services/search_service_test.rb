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

  test "search_notes is case-sensitive" do
    results_upper = SearchService.search_notes("MVT", quiet: true)
    results_lower = SearchService.search_notes("mvt", quiet: true)

    # Should find with correct case
    assert_equal 1, results_upper.size
    # Lowercase should not match
    assert_empty results_lower
  end

  test "search_notes takes % and _ as plain characters" do
    items(:item_with_notes).update_columns(notes: "50% of a_b")

    assert_equal [ 1, 1, 0, 0 ], [ "50%", "a_b", "5%b", "a_" + "_" ].map { |term| SearchService.search_notes(term, quiet: true).size }
  end

  # Rails saves these characters as \u0026 and \u003c in a JSON column.
  test "search_notes finds & and < in apparatus notes" do
    readings(:reading_with_apparatus_notes).update!(apparatus_notes: { "note" => "S1 & S2 <om.>" })

    assert_equal [ 1, 1 ], [ "S1 & S2", "<om" ].map { |term| SearchService.search_notes(term, quiet: true).size }
  end

  # Tests for SearchService#search

  test "search ignores case, also for letters with diacritics" do
    lines(:one).update_columns(iast: "Śivaśaktyātmakaṃ", translation_en: "Āgama")
    lemma = Lemma.create!(lemma: "शिव", iast: "Śiva", definition_html: "x")
    items(:item_with_notes).update_columns(form: "Ṛṣi")

    %w[śivaś ŚIVAŚ Śivaś].each { |query| assert_equal [ lines(:one).id ], ids(query, :verses), query }
    assert_equal [ lines(:one).id ], ids("āGAMA", :translations)
    assert_equal [ lemma.lemma ], search("ŚIVA", :word_definitions).pluck(:lemma)
    assert_equal [ items(:item_with_notes).original.line_id ], ids("ṛṢI", :word_usages)
  end

  test "search finds Devanagari" do
    assert_equal [ lines(:line_without_readings).id ], ids("शिवशक्त्या", :verses)
  end

  test "search takes %, _ and backslash as plain characters" do
    lines(:one).update_columns(iast: 'half 50% a_b c\d')

    [ "50%", "a_b", 'c\d' ].each { |query| assert_equal [ lines(:one).id ], ids(query, :verses), query }
    [ "h%f", "a_" + "_", "_" * 3 ].each { |query| assert_empty ids(query, :verses), query }
  end

  private

  def search(query, kind) = SearchService.new(query).search[kind]
  def ids(query, kind) = search(query, kind).pluck(:id)
end
