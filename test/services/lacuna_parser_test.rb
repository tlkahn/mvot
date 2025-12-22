require "test_helper"

class LacunaParserTest < ActiveSupport::TestCase
  # Disable fixtures for this test since it's a pure service test
  self.use_instantiated_fixtures = false
  self.fixture_table_names = []

  # === Basic Parsing ===

  test "returns nil for non-lacuna text" do
    result = LacunaParser.parse("This is just a regular note")
    assert_nil result
  end

  test "returns nil for blank input" do
    assert_nil LacunaParser.parse("")
    assert_nil LacunaParser.parse(nil)
    assert_nil LacunaParser.parse("   ")
  end

  # === Format 1: Simple verse range ===
  # "1.14c-1.15b (IM127): lac." - entire verse range missing

  test "parses simple verse range lacuna" do
    note = "1.14c-1.15b (IM127): lac."
    result = LacunaParser.parse(note)

    assert_not_nil result
    assert_equal "1.14c", result[:start_locus]
    assert_equal "1.15b", result[:end_locus]
    assert_equal "IM127", result[:siglum]
    assert_nil result[:position_modifier]
    assert_empty result[:corrupt_segments]
    assert_equal note, result[:raw_note]
    assert result[:note_fingerprint].present?
  end

  test "parses verse range with space in siglum" do
    note = "1.14c-1.15b (S. 617): lac."
    result = LacunaParser.parse(note)

    assert_not_nil result
    assert_equal "1.14c", result[:start_locus]
    assert_equal "1.15b", result[:end_locus]
    assert_equal "S. 617", result[:siglum]
  end

  test "parses single pada range within same verse" do
    note = "1.3a-d (K1): lac."
    result = LacunaParser.parse(note)

    assert_not_nil result
    assert_equal "1.3a", result[:start_locus]
    assert_equal "d", result[:end_locus]
  end

  # === Format 2: Single locus with corrupt text and position modifier ===
  # "1.4d post †kiṃ vā śa…† (S999): lac."

  test "parses single locus with post modifier and corrupt text" do
    note = "1.4d post †kiṃ vā śa…† (S999): lac."
    result = LacunaParser.parse(note)

    assert_not_nil result
    assert_equal "1.4d", result[:start_locus]
    assert_nil result[:end_locus]
    assert_equal "S999", result[:siglum]
    assert_equal "post", result[:position_modifier]
    assert_equal 1, result[:corrupt_segments].length
    assert_nil result[:corrupt_segments][0][:pada]
    assert_equal "kiṃ vā śa…", result[:corrupt_segments][0][:text]
  end

  test "parses single locus with ante modifier" do
    note = "2.1a ante †corrupt† (K1): lac."
    result = LacunaParser.parse(note)

    assert_not_nil result
    assert_equal "2.1a", result[:start_locus]
    assert_equal "ante", result[:position_modifier]
    assert_equal "corrupt", result[:corrupt_segments][0][:text]
  end

  test "parses single locus with ad modifier" do
    note = "3.5c ad †text† (N2): lac."
    result = LacunaParser.parse(note)

    assert_not_nil result
    assert_equal "3.5c", result[:start_locus]
    assert_equal "ad", result[:position_modifier]
  end

  test "parses single locus with corrupt text but no position modifier" do
    note = "1.2b †damaged text† (S617): lac."
    result = LacunaParser.parse(note)

    assert_not_nil result
    assert_equal "1.2b", result[:start_locus]
    assert_nil result[:position_modifier]
    assert_equal "damaged text", result[:corrupt_segments][0][:text]
  end

  # === Format 3: Multiple pada-specific corrupt texts ===
  # "1.11a †ttvato†, c †rā devo†, d †śakti† (S999): lac."

  test "parses multiple pada corrupt texts" do
    note = "1.11a †ttvato†, c †rā devo†, d †śakti† (S999): lac."
    result = LacunaParser.parse(note)

    assert_not_nil result
    assert_equal "1.11a", result[:start_locus]
    assert_nil result[:end_locus]
    assert_equal "S999", result[:siglum]
    assert_nil result[:position_modifier]

    assert_equal 3, result[:corrupt_segments].length

    # First segment - associated with start locus
    assert_nil result[:corrupt_segments][0][:pada]
    assert_equal "ttvato", result[:corrupt_segments][0][:text]

    # Second segment - pada c
    assert_equal "c", result[:corrupt_segments][1][:pada]
    assert_equal "rā devo", result[:corrupt_segments][1][:text]

    # Third segment - pada d
    assert_equal "d", result[:corrupt_segments][2][:pada]
    assert_equal "śakti", result[:corrupt_segments][2][:text]
  end

  test "parses two pada corrupt texts" do
    note = "2.5b †first part†, d †second part† (K1): lac."
    result = LacunaParser.parse(note)

    assert_not_nil result
    assert_equal "2.5b", result[:start_locus]
    assert_equal 2, result[:corrupt_segments].length
    assert_nil result[:corrupt_segments][0][:pada]
    assert_equal "first part", result[:corrupt_segments][0][:text]
    assert_equal "d", result[:corrupt_segments][1][:pada]
    assert_equal "second part", result[:corrupt_segments][1][:text]
  end

  # === Simple locus without corrupt text ===

  test "parses simple single locus lacuna" do
    note = "1.5a (K1): lac."
    result = LacunaParser.parse(note)

    assert_not_nil result
    assert_equal "1.5a", result[:start_locus]
    assert_nil result[:end_locus]
    assert_equal "K1", result[:siglum]
    assert_nil result[:position_modifier]
    assert_empty result[:corrupt_segments]
  end

  # === Edge cases ===

  test "handles lac without trailing period" do
    note = "1.1a (K1): lac"
    result = LacunaParser.parse(note)

    assert_not_nil result
    assert_equal "1.1a", result[:start_locus]
  end

  test "is case insensitive for lac marker" do
    note = "1.1a (K1): LAC."
    result = LacunaParser.parse(note)

    assert_not_nil result
    assert_equal "1.1a", result[:start_locus]
  end

  test "handles complex verse numbers" do
    note = "10.125cd (S617): lac."
    result = LacunaParser.parse(note)

    assert_not_nil result
    assert_equal "10.125cd", result[:start_locus]
  end

  test "handles dagger symbols with various content" do
    note = "1.1a †śrī-devī uvā°† (K1): lac."
    result = LacunaParser.parse(note)

    assert_not_nil result
    assert_equal "śrī-devī uvā°", result[:corrupt_segments][0][:text]
  end

  # === Fingerprint generation ===

  test "generates consistent fingerprint for same note" do
    note = "1.14c-1.15b (IM127): lac."
    result1 = LacunaParser.parse(note)
    result2 = LacunaParser.parse(note)

    assert_equal result1[:note_fingerprint], result2[:note_fingerprint]
  end

  test "generates different fingerprint for different notes" do
    result1 = LacunaParser.parse("1.14c-1.15b (IM127): lac.")
    result2 = LacunaParser.parse("1.14c-1.15b (K1): lac.")

    assert_not_equal result1[:note_fingerprint], result2[:note_fingerprint]
  end

  test "fingerprint is SHA256 hex digest" do
    note = "1.1a (K1): lac."
    result = LacunaParser.parse(note)

    # SHA256 hex digest is 64 characters
    assert_equal 64, result[:note_fingerprint].length
    assert_match(/\A[0-9a-f]+\z/, result[:note_fingerprint])
  end

  # === Batch parsing ===

  test "parse_all extracts all lacuna notes from text" do
    text = <<~TEXT
      Some editorial content here.
      1.14c-1.15b (IM127): lac.
      More discussion about the text.
      1.4d post †kiṃ vā śa…† (S999): lac.
      Final notes.
    TEXT

    results = LacunaParser.parse_all(text)

    assert_equal 2, results.length
    assert_equal "1.14c", results[0][:start_locus]
    assert_equal "1.4d", results[1][:start_locus]
  end

  test "parse_all returns empty array when no lacunae found" do
    text = "This text has no lacuna notes."
    results = LacunaParser.parse_all(text)

    assert_equal [], results
  end

  test "parse_all handles blank input" do
    assert_equal [], LacunaParser.parse_all("")
    assert_equal [], LacunaParser.parse_all(nil)
  end
end
