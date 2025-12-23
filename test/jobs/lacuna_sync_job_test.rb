require "test_helper"

class LacunaSyncJobTest < ActiveJob::TestCase
  # Include fixtures support
  fixtures :all

  def setup
    @line = lines(:one)
    @work = works(:one)
    @manuscript = manuscripts(:vijnanabhairava_manuscript)
  end

  # Helper to set translation_en with apparatus section
  # LacunaSyncJob reads from translation_en, splitting on "---"
  def set_critical_apparatus(line, text)
    if text.present?
      # Format: English translation section + separator + apparatus notes
      translation_en = "English translation\n---\n#{text}"
    else
      translation_en = nil
    end
    line.update_columns(translation_en: translation_en)
  end

  # === Basic Job Behavior ===

  test "job is enqueued correctly" do
    assert_enqueued_with(job: LacunaSyncJob) do
      LacunaSyncJob.perform_later
    end
  end

  test "job runs without errors for empty database" do
    # Clear all lines' translation_en (job reads apparatus from there)
    Line.update_all(translation_en: nil)

    assert_nothing_raised do
      LacunaSyncJob.perform_now
    end
  end

  # === Creating Lacunae from Notes ===

  test "creates lacuna record from line critical_apparatus" do
    # Set up a line with a lacuna note
    set_critical_apparatus(@line, "1.14c-1.15b (S. 617): lac.")

    # Clear any existing lacunae
    Lacuna.delete_all

    LacunaSyncJob.perform_now(work_id: @work.id)

    assert_equal 1, Lacuna.count
    lacuna = Lacuna.first

    assert_equal @line, lacuna.line
    assert_equal @manuscript, lacuna.manuscript
    assert_equal "1.14c", lacuna.start_locus
    assert_equal "1.15b", lacuna.end_locus
    assert_not lacuna.stale
  end

  test "creates multiple lacunae from single critical_apparatus" do
    # Set up a line with multiple lacuna notes
    set_critical_apparatus(@line, <<~NOTES)
      1.14c-1.15b (S. 617): lac.
      Some other text here.
      1.4d post †corrupt† (K1): lac.
    NOTES

    Lacuna.delete_all

    LacunaSyncJob.perform_now(work_id: @work.id)

    assert_equal 2, Lacuna.count
    assert Lacuna.find_by(start_locus: "1.14c")
    assert Lacuna.find_by(start_locus: "1.4d")
  end

  test "skips lacuna notes with unknown sigla" do
    # Set up a line with a lacuna note for a non-existent manuscript
    set_critical_apparatus(@line, "1.1a (UNKNOWN99): lac.")

    Lacuna.delete_all

    LacunaSyncJob.perform_now(work_id: @work.id)

    assert_equal 0, Lacuna.count
  end

  # === Updating Existing Lacunae ===

  test "does not create duplicate lacunae for same note" do
    set_critical_apparatus(@line, "1.14c-1.15b (S. 617): lac.")

    Lacuna.delete_all

    # Run sync twice
    LacunaSyncJob.perform_now(work_id: @work.id)
    LacunaSyncJob.perform_now(work_id: @work.id)

    assert_equal 1, Lacuna.count
  end

  test "reactivates stale lacuna when note reappears" do
    set_critical_apparatus(@line, "1.14c-1.15b (S. 617): lac.")

    Lacuna.delete_all

    # Create initial lacuna
    LacunaSyncJob.perform_now(work_id: @work.id)
    lacuna = Lacuna.first

    # Mark it as stale (simulating it was removed from source)
    lacuna.mark_stale!
    assert lacuna.reload.stale

    # Run sync again - should reactivate
    LacunaSyncJob.perform_now(work_id: @work.id)
    lacuna.reload

    assert_not lacuna.stale
  end

  # === Marking Stale Records ===

  test "marks lacunae as stale when note is removed from source" do
    # Create initial lacuna
    set_critical_apparatus(@line, "1.14c-1.15b (S. 617): lac.")
    Lacuna.delete_all
    LacunaSyncJob.perform_now(work_id: @work.id)

    lacuna = Lacuna.first
    assert_not lacuna.stale

    # Remove the note from source
    set_critical_apparatus(@line, "No lacuna notes here.")

    # Run sync again
    LacunaSyncJob.perform_now(work_id: @work.id)
    lacuna.reload

    assert lacuna.stale
  end

  test "marks lacunae as stale when critical_apparatus is cleared" do
    set_critical_apparatus(@line, "1.14c-1.15b (S. 617): lac.")
    Lacuna.delete_all
    LacunaSyncJob.perform_now(work_id: @work.id)

    lacuna = Lacuna.first
    set_critical_apparatus(@line, nil)

    LacunaSyncJob.perform_now(work_id: @work.id)
    lacuna.reload

    assert lacuna.stale
  end

  # === Scoped Syncing ===

  test "scopes sync to specific work when work_id provided" do
    # Create a second work with a manuscript
    other_work = Work.create!(name: "Other Work", slug: "other-work")
    other_manuscript = Manuscript.create!(work: other_work, identifiers: { items: [ { type: "siglum", value: "X1" } ] })
    other_line = Line.create!(work: other_work, raw_line: "test")
    set_critical_apparatus(other_line, "1.1a (X1): lac.")

    set_critical_apparatus(@line, "1.14c-1.15b (S. 617): lac.")
    Lacuna.delete_all

    # Sync only the first work
    LacunaSyncJob.perform_now(work_id: @work.id)

    # Only the first work's lacuna should be created
    assert_equal 1, Lacuna.count
    assert_equal @line, Lacuna.first.line
  end

  test "syncs all works when no work_id provided" do
    # Create a second work with a manuscript and line
    other_work = Work.create!(name: "Other Work", slug: "other-work")
    other_manuscript = Manuscript.create!(work: other_work, identifiers: { items: [ { type: "siglum", value: "X1" } ] })
    other_line = Line.create!(work: other_work, raw_line: "test")
    set_critical_apparatus(other_line, "1.1a (X1): lac.")

    set_critical_apparatus(@line, "1.14c-1.15b (S. 617): lac.")
    Lacuna.delete_all

    # Sync all works
    LacunaSyncJob.perform_now

    # Both works' lacunae should be created
    assert_equal 2, Lacuna.count
  end

  # === Siglum Matching ===

  test "matches siglum with spaces correctly" do
    # The fixture manuscript has siglum "S. 617"
    set_critical_apparatus(@line, "1.1a (S. 617): lac.")
    Lacuna.delete_all

    LacunaSyncJob.perform_now(work_id: @work.id)

    assert_equal 1, Lacuna.count
    assert_equal @manuscript, Lacuna.first.manuscript
  end

  test "matches siglum case-insensitively" do
    # Create a manuscript with lowercase siglum
    ms = Manuscript.create!(work: @work, identifiers: { items: [ { type: "siglum", value: "test1" } ] })
    set_critical_apparatus(@line, "1.1a (TEST1): lac.")
    Lacuna.delete_all

    LacunaSyncJob.perform_now(work_id: @work.id)

    assert_equal 1, Lacuna.count
    assert_equal ms, Lacuna.first.manuscript
  end

  # === Last Synced Timestamp ===

  test "updates last_synced_at on sync" do
    set_critical_apparatus(@line, "1.14c-1.15b (S. 617): lac.")
    Lacuna.delete_all

    freeze_time do
      LacunaSyncJob.perform_now(work_id: @work.id)

      lacuna = Lacuna.first
      assert_in_delta Time.current, lacuna.last_synced_at, 1.second
    end
  end
end
