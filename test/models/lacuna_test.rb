require "test_helper"

class LacunaTest < ActiveSupport::TestCase
  def setup
    @range_lacuna = lacunae(:range_lacuna)
    @single_with_corrupt = lacunae(:single_with_corrupt_text)
    @multiple_padas = lacunae(:multiple_padas_corrupt)
    @stale_lacuna = lacunae(:stale_lacuna)
  end

  # === Associations ===

  test "belongs to line" do
    assert_respond_to @range_lacuna, :line
    assert_instance_of Line, @range_lacuna.line
  end

  test "belongs to manuscript" do
    assert_respond_to @range_lacuna, :manuscript
    assert_instance_of Manuscript, @range_lacuna.manuscript
  end

  test "has one work through line" do
    assert_respond_to @range_lacuna, :work
    assert_equal @range_lacuna.line.work, @range_lacuna.work
  end

  # === Validations ===

  test "requires start_locus" do
    lacuna = Lacuna.new(
      line: lines(:one),
      manuscript: manuscripts(:vijnanabhairava_manuscript),
      raw_note: "test note",
      note_fingerprint: "abc123",
      last_synced_at: Time.current
    )
    assert_not lacuna.valid?
    assert_includes lacuna.errors[:start_locus], "can't be blank"
  end

  test "requires raw_note" do
    lacuna = Lacuna.new(
      line: lines(:one),
      manuscript: manuscripts(:vijnanabhairava_manuscript),
      start_locus: "1.1",
      note_fingerprint: "abc123",
      last_synced_at: Time.current
    )
    assert_not lacuna.valid?
    assert_includes lacuna.errors[:raw_note], "can't be blank"
  end

  test "requires note_fingerprint" do
    lacuna = Lacuna.new(
      line: lines(:one),
      manuscript: manuscripts(:vijnanabhairava_manuscript),
      start_locus: "1.1",
      raw_note: "test note",
      last_synced_at: Time.current
    )
    assert_not lacuna.valid?
    assert_includes lacuna.errors[:note_fingerprint], "can't be blank"
  end

  test "requires last_synced_at" do
    lacuna = Lacuna.new(
      line: lines(:one),
      manuscript: manuscripts(:vijnanabhairava_manuscript),
      start_locus: "1.1",
      raw_note: "test note",
      note_fingerprint: "abc123"
    )
    assert_not lacuna.valid?
    assert_includes lacuna.errors[:last_synced_at], "can't be blank"
  end

  test "valid with all required attributes" do
    lacuna = Lacuna.new(
      line: lines(:one),
      manuscript: manuscripts(:vijnanabhairava_manuscript),
      start_locus: "1.1",
      raw_note: "1.1 (S. 617): lac.",
      note_fingerprint: Digest::SHA256.hexdigest("1.1 (S. 617): lac."),
      last_synced_at: Time.current
    )
    assert lacuna.valid?
  end

  # === Scopes ===

  test "active scope excludes stale records" do
    active_lacunae = Lacuna.active
    assert_includes active_lacunae, @range_lacuna
    assert_includes active_lacunae, @single_with_corrupt
    assert_not_includes active_lacunae, @stale_lacuna
  end

  test "stale_records scope returns only stale records" do
    stale_records = Lacuna.stale_records
    assert_includes stale_records, @stale_lacuna
    assert_not_includes stale_records, @range_lacuna
  end

  test "for_manuscript scope filters by manuscript" do
    manuscript = manuscripts(:vijnanabhairava_manuscript)
    lacunae_for_ms = Lacuna.for_manuscript(manuscript)

    assert_includes lacunae_for_ms, @range_lacuna
    assert_not_includes lacunae_for_ms, @single_with_corrupt  # belongs to kashmir_manuscript
  end

  test "for_work scope filters by work" do
    work = works(:one)
    lacunae_for_work = Lacuna.for_work(work)

    # All fixtures belong to work :one through their lines
    assert_includes lacunae_for_work, @range_lacuna
    assert_includes lacunae_for_work, @single_with_corrupt
    assert_includes lacunae_for_work, @multiple_padas
  end

  test "by_locus scope orders by start_locus" do
    ordered = Lacuna.by_locus.to_a
    loci = ordered.map(&:start_locus)
    assert_equal loci.sort, loci
  end

  test "spanning_locus finds lacunae that include the given locus" do
    # @range_lacuna spans "1.14c" to "1.15b"
    # Should find it when querying for "1.14c", "1.15a", or "1.15b"
    assert_includes Lacuna.spanning_locus("1.14c"), @range_lacuna
    assert_includes Lacuna.spanning_locus("1.15a"), @range_lacuna
    assert_includes Lacuna.spanning_locus("1.15b"), @range_lacuna

    # Should NOT find it for loci outside the range
    assert_not_includes Lacuna.spanning_locus("1.14b"), @range_lacuna
    assert_not_includes Lacuna.spanning_locus("1.15c"), @range_lacuna
  end

  test "spanning_locus finds single-locus lacunae" do
    # @single_with_corrupt has start_locus "1.4d" with no end_locus
    assert_includes Lacuna.spanning_locus("1.4d"), @single_with_corrupt
    assert_not_includes Lacuna.spanning_locus("1.4c"), @single_with_corrupt
  end

  # === Instance Methods ===

  test "range? returns true for lacunae with end_locus" do
    assert @range_lacuna.range?
    assert_not @single_with_corrupt.range?
    assert_not @multiple_padas.range?
  end

  test "has_corrupt_text? returns true when corrupt_segments present" do
    assert @single_with_corrupt.has_corrupt_text?
    assert @multiple_padas.has_corrupt_text?
    assert_not @range_lacuna.has_corrupt_text?
  end

  test "locus_display returns range format for range lacunae" do
    assert_equal "1.14c-1.15b", @range_lacuna.locus_display
  end

  test "locus_display returns single locus for non-range lacunae" do
    assert_equal "1.4d", @single_with_corrupt.locus_display
    assert_equal "1.11a", @multiple_padas.locus_display
  end

  test "description includes locus and position modifier" do
    desc = @single_with_corrupt.description
    assert_includes desc, "1.4d"
    assert_includes desc, "post"
  end

  test "description includes corrupt text segments" do
    desc = @single_with_corrupt.description
    assert_includes desc, "kiṃ vā śa…"
  end

  test "description includes multiple pada corrupt texts" do
    desc = @multiple_padas.description
    assert_includes desc, "ttvato"
    assert_includes desc, "rā devo"
    assert_includes desc, "śakti"
  end

  test "description includes range for range lacunae" do
    desc = @range_lacuna.description
    assert_includes desc, "1.14c-1.15b"
  end

  test "to_latex_dfootnote formats correctly" do
    latex = @range_lacuna.to_latex_dfootnote
    assert_includes latex, "1.14c-1.15b"
    assert_includes latex, "lac."
    assert_includes latex, @range_lacuna.manuscript.siglum
  end

  # === Soft Delete Methods ===

  test "mark_stale! sets stale to true" do
    assert_not @range_lacuna.stale
    @range_lacuna.mark_stale!
    assert @range_lacuna.reload.stale
  end

  test "reactivate! sets stale to false and updates last_synced_at" do
    assert @stale_lacuna.stale
    old_synced_at = @stale_lacuna.last_synced_at

    @stale_lacuna.reactivate!
    @stale_lacuna.reload

    assert_not @stale_lacuna.stale
    assert @stale_lacuna.last_synced_at > old_synced_at
  end

  test "mark_stale_except marks records not in given IDs as stale" do
    # Keep only @range_lacuna active
    Lacuna.mark_stale_except([ @range_lacuna.id ])

    @range_lacuna.reload
    @single_with_corrupt.reload
    @multiple_padas.reload

    assert_not @range_lacuna.stale
    assert @single_with_corrupt.stale
    assert @multiple_padas.stale
  end

  test "cleanup_stale_older_than deletes old stale records" do
    # @stale_lacuna was synced 1 day ago
    initial_count = Lacuna.count

    Lacuna.cleanup_stale_older_than(12.hours)

    assert_equal initial_count - 1, Lacuna.count
    assert_nil Lacuna.find_by(id: @stale_lacuna.id)
  end

  test "cleanup_stale_older_than preserves recent stale records" do
    # Mark @range_lacuna as stale but with current timestamp
    @range_lacuna.update!(stale: true)

    Lacuna.cleanup_stale_older_than(12.hours)

    # Should still exist because it was updated recently
    assert Lacuna.find_by(id: @range_lacuna.id)
  end

  # === Table Name ===

  test "uses lacunae table name" do
    assert_equal "lacunae", Lacuna.table_name
  end

  # === Locus Parsing and Comparison ===

  test "parse_locus parses simple locus" do
    result = Lacuna.parse_locus("1.4d")
    assert_equal({ chapter: 1, verse: 4, pada: "d" }, result)
  end

  test "parse_locus parses multi-digit chapter and verse" do
    result = Lacuna.parse_locus("12.145c")
    assert_equal({ chapter: 12, verse: 145, pada: "c" }, result)
  end

  test "parse_locus parses locus without pada" do
    result = Lacuna.parse_locus("1.4")
    assert_equal({ chapter: 1, verse: 4, pada: "" }, result)
  end

  test "parse_locus parses multi-character pada" do
    result = Lacuna.parse_locus("1.4ab")
    assert_equal({ chapter: 1, verse: 4, pada: "ab" }, result)
  end

  test "parse_locus returns nil for blank input" do
    assert_nil Lacuna.parse_locus(nil)
    assert_nil Lacuna.parse_locus("")
  end

  test "parse_locus returns nil for invalid format" do
    assert_nil Lacuna.parse_locus("invalid")
    assert_nil Lacuna.parse_locus("1.4.5a")
  end

  test "locus_compare orders by chapter first" do
    a = Lacuna.parse_locus("1.99z")
    b = Lacuna.parse_locus("2.1a")
    assert_equal(-1, Lacuna.locus_compare(a, b))
    assert_equal(1, Lacuna.locus_compare(b, a))
  end

  test "locus_compare orders by verse within same chapter" do
    a = Lacuna.parse_locus("1.4d")
    b = Lacuna.parse_locus("1.14c")
    assert_equal(-1, Lacuna.locus_compare(a, b))
    assert_equal(1, Lacuna.locus_compare(b, a))
  end

  test "locus_compare orders by pada within same verse" do
    a = Lacuna.parse_locus("1.4a")
    b = Lacuna.parse_locus("1.4d")
    assert_equal(-1, Lacuna.locus_compare(a, b))
    assert_equal(1, Lacuna.locus_compare(b, a))
  end

  test "locus_compare returns 0 for equal loci" do
    a = Lacuna.parse_locus("1.4d")
    b = Lacuna.parse_locus("1.4d")
    assert_equal(0, Lacuna.locus_compare(a, b))
  end

  test "locus_compare puts empty pada before any pada" do
    a = Lacuna.parse_locus("1.4")
    b = Lacuna.parse_locus("1.4a")
    assert_equal(-1, Lacuna.locus_compare(a, b))
  end

  # === covers_locus? ===

  test "covers_locus? returns true for exact match on single lacuna" do
    assert @single_with_corrupt.covers_locus?("1.4d")
  end

  test "covers_locus? returns false for non-matching single lacuna" do
    assert_not @single_with_corrupt.covers_locus?("1.4c")
    assert_not @single_with_corrupt.covers_locus?("1.5a")
  end

  test "covers_locus? returns true for locus within range" do
    # @range_lacuna spans 1.14c to 1.15b
    assert @range_lacuna.covers_locus?("1.14c")  # start
    assert @range_lacuna.covers_locus?("1.14d")  # middle
    assert @range_lacuna.covers_locus?("1.15a")  # middle
    assert @range_lacuna.covers_locus?("1.15b")  # end
  end

  test "covers_locus? returns false for locus outside range" do
    assert_not @range_lacuna.covers_locus?("1.14b")  # before
    assert_not @range_lacuna.covers_locus?("1.15c")  # after
    assert_not @range_lacuna.covers_locus?("1.13d")  # different verse
    assert_not @range_lacuna.covers_locus?("2.14c")  # different chapter
  end

  test "covers_locus? returns false for blank locus" do
    assert_not @range_lacuna.covers_locus?(nil)
    assert_not @range_lacuna.covers_locus?("")
  end

  test "covers_locus? returns false for invalid locus format" do
    assert_not @range_lacuna.covers_locus?("invalid")
  end

  test "covers_locus? with no pada returns true when verse overlaps lacuna range" do
    # @range_lacuna spans 1.14c to 1.15b
    # Verse 1.14 overlaps (1.14c and 1.14d are in range)
    assert @range_lacuna.covers_locus?("1.14")
    # Verse 1.15 overlaps (1.15a and 1.15b are in range)
    assert @range_lacuna.covers_locus?("1.15")
  end

  test "covers_locus? with no pada returns false when verse does not overlap lacuna" do
    # @range_lacuna spans 1.14c to 1.15b
    assert_not @range_lacuna.covers_locus?("1.13")  # before range
    assert_not @range_lacuna.covers_locus?("1.16")  # after range
    assert_not @range_lacuna.covers_locus?("2.14")  # different chapter
  end

  test "covers_locus? with no pada works for single-locus lacunae" do
    # @single_with_corrupt has start_locus "1.4d" (single pada)
    # Verse 1.4 should overlap because 1.4d is in it
    assert @single_with_corrupt.covers_locus?("1.4")
    assert_not @single_with_corrupt.covers_locus?("1.3")
    assert_not @single_with_corrupt.covers_locus?("1.5")
  end

  # === covers_lemma? ===

  test "covers_lemma? returns true when lemma in corrupt segments" do
    # @single_with_corrupt has corrupt_segments: [{pada: nil, text: "kiṃ vā śa…"}]
    assert @single_with_corrupt.covers_lemma?("kiṃ")
    assert @single_with_corrupt.covers_lemma?("vā")
    assert @single_with_corrupt.covers_lemma?("kiṃ vā")
  end

  test "covers_lemma? returns false when lemma not in corrupt segments" do
    assert_not @single_with_corrupt.covers_lemma?("something_else")
    assert_not @single_with_corrupt.covers_lemma?("xyz")
  end

  test "covers_lemma? returns false when no corrupt segments" do
    assert_not @range_lacuna.covers_lemma?("any_text")
  end

  test "covers_lemma? returns false for blank lemma" do
    assert_not @single_with_corrupt.covers_lemma?(nil)
    assert_not @single_with_corrupt.covers_lemma?("")
  end

  test "covers_lemma? checks all corrupt segments" do
    # @multiple_padas has multiple corrupt segments
    assert @multiple_padas.covers_lemma?("ttvato")
    assert @multiple_padas.covers_lemma?("rā devo")
    assert @multiple_padas.covers_lemma?("śakti")
  end

  # === missing? ===

  test "missing? returns true when locus covered and no lemma specified" do
    assert @single_with_corrupt.missing?("1.4d")
    assert @range_lacuna.missing?("1.14c")
    assert @range_lacuna.missing?("1.15a")
  end

  test "missing? returns false when locus not covered" do
    assert_not @single_with_corrupt.missing?("1.4c")
    assert_not @range_lacuna.missing?("1.16a")
  end

  test "missing? with lemma returns true when lemma in corrupt segments" do
    assert @single_with_corrupt.missing?("1.4d", lemma_text: "kiṃ")
  end

  test "missing? with lemma returns false when lemma not in corrupt segments" do
    assert_not @single_with_corrupt.missing?("1.4d", lemma_text: "something_else")
  end

  test "missing? with lemma returns true for range lacuna without corrupt segments" do
    # Range lacunae without corrupt segments mean entire range is missing
    assert @range_lacuna.missing?("1.14c", lemma_text: "any_lemma")
  end

  # === Class Methods: affecting and missing_from? ===

  test "affecting returns lacunae that affect a manuscript at given locus" do
    manuscript = @single_with_corrupt.manuscript
    lacunae = Lacuna.affecting(manuscript: manuscript, locus: "1.4d")

    assert_includes lacunae, @single_with_corrupt
  end

  test "affecting returns empty array when no lacunae affect locus" do
    manuscript = @single_with_corrupt.manuscript
    lacunae = Lacuna.affecting(manuscript: manuscript, locus: "9.99a")

    assert_empty lacunae
  end

  test "affecting excludes stale lacunae" do
    manuscript = @stale_lacuna.manuscript
    lacunae = Lacuna.affecting(manuscript: manuscript, locus: "2.1a")

    assert_not_includes lacunae, @stale_lacuna
  end

  test "affecting with lemma filters by corrupt segments" do
    manuscript = @single_with_corrupt.manuscript
    lacunae_matching = Lacuna.affecting(manuscript: manuscript, locus: "1.4d", lemma_text: "kiṃ")
    lacunae_not_matching = Lacuna.affecting(manuscript: manuscript, locus: "1.4d", lemma_text: "xyz")

    assert_includes lacunae_matching, @single_with_corrupt
    assert_not_includes lacunae_not_matching, @single_with_corrupt
  end

  test "missing_from? returns true when locus is in lacuna" do
    manuscript = @range_lacuna.manuscript
    assert Lacuna.missing_from?(manuscript: manuscript, locus: "1.14c")
    assert Lacuna.missing_from?(manuscript: manuscript, locus: "1.15a")
  end

  test "missing_from? returns false when locus is not in any lacuna" do
    manuscript = @range_lacuna.manuscript
    assert_not Lacuna.missing_from?(manuscript: manuscript, locus: "9.99a")
  end

  test "missing_from? with lemma checks corrupt segments" do
    manuscript = @single_with_corrupt.manuscript
    assert Lacuna.missing_from?(manuscript: manuscript, locus: "1.4d", lemma_text: "kiṃ")
    assert_not Lacuna.missing_from?(manuscript: manuscript, locus: "1.4d", lemma_text: "xyz")
  end
  # === Whole verses ===

  test "touches? and covers? tell a verse with a gap from a verse that is missing" do
    gap = { start_locus: "1.14c", end_locus: "1.16d" }
    assert_equal %i[none part whole whole none], [ 13, 14, 15, 16, 17 ].map { |verse| missing_of(verse, **gap) }
    assert_equal %i[none whole], [ %w[a b], %w[c d] ].map { |padas| missing_of(14, *padas, **gap) }
    assert_equal :none, missing_of(15, chapter: 2, **gap)
  end

  test "a verse with three halves is not missing if the gap ends before the third" do
    assert_equal :part, missing_of(23, "a", "f", start_locus: "1.23a", end_locus: "1.23d")
    assert_equal :whole, missing_of(23, "a", "f", start_locus: "1.23a", end_locus: "1.24a")
  end

  test "gaps with one locus, a short end, or no pada" do
    { [ "1.5bc", nil ] => :part, [ "1.5a", "d" ] => :whole, [ "1.5b", "d" ] => :part, [ "1.5", nil ] => :whole,
      [ "1.4", "1.6" ] => :whole, [ "?", nil ] => :none, [ "1.4a", "?" ] => :none }.each do |(first, last), expected|
      assert_equal expected, missing_of(5, start_locus: first, end_locus: last), "#{first} to #{last}"
    end
  end

  test "a gap that names its words, or begins after or before some, never covers a verse" do
    words = [ { "pada" => nil, "text" => "kiṃ vā" } ]

    assert_equal :part, missing_of(5, start_locus: "1.5", corrupt_segments: words)
    assert_equal :part, missing_of(5, start_locus: "1.5", position_modifier: "post")
  end

  private

  def missing_of(verse, first = "a", last = "d", chapter: 1, **gap)
    lacuna, padas = Lacuna.new(gap), [ first, last ].map { |pada| [ chapter, verse, pada ] }

    lacuna.covers?(*padas) ? :whole : lacuna.touches?(*padas) ? :part : :none
  end
end
