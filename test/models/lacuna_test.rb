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
end
