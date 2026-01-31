require "test_helper"

class VersionTest < ActiveSupport::TestCase
  setup do
    @admin = users(:admin)
    @line = lines(:one)
  end

  test "valid version with all required attributes" do
    version = Version.new(
      versionable: @line,
      user: @admin,
      event: "update",
      changes_data: { "iast" => { "before" => "old", "after" => "new" } }
    )
    assert version.valid?
  end

  test "invalid without event" do
    version = Version.new(versionable: @line, user: @admin)
    assert_not version.valid?
    assert_includes version.errors[:event], "can't be blank"
  end

  test "invalid with unknown event" do
    version = Version.new(versionable: @line, user: @admin, event: "unknown")
    assert_not version.valid?
    assert_includes version.errors[:event], "is not included in the list"
  end

  test "valid events are create, update, destroy" do
    %w[create update destroy].each do |event|
      version = Version.new(versionable: @line, user: @admin, event: event)
      assert version.valid?, "#{event} should be valid"
    end
  end

  test "user is optional for system changes" do
    version = Version.new(versionable: @line, user: nil, event: "update")
    assert version.valid?
  end

  # Scopes
  test "unreviewed scope returns only unreviewed versions" do
    reviewed = Version.create!(versionable: @line, event: "update", reviewed: true)
    unreviewed = Version.create!(versionable: @line, event: "update", reviewed: false)

    assert_includes Version.unreviewed, unreviewed
    assert_not_includes Version.unreviewed, reviewed
  end

  test "reviewed scope returns only reviewed versions" do
    reviewed = Version.create!(versionable: @line, event: "update", reviewed: true)
    unreviewed = Version.create!(versionable: @line, event: "update", reviewed: false)

    assert_includes Version.reviewed, reviewed
    assert_not_includes Version.reviewed, unreviewed
  end

  test "recent scope orders by created_at descending" do
    VersionComment.delete_all
    Version.delete_all
    old = Version.create!(versionable: @line, event: "update", created_at: 2.days.ago)
    new = Version.create!(versionable: @line, event: "update", created_at: 1.day.ago)

    versions = Version.recent
    assert_equal new, versions.first
    assert_equal old, versions.second
  end

  test "for_type scope filters by versionable_type" do
    line_version = Version.create!(versionable: @line, event: "update")
    original = originals(:one)
    original_version = Version.create!(versionable: original, event: "update")

    assert_includes Version.for_type("Line"), line_version
    assert_not_includes Version.for_type("Line"), original_version
  end

  test "since scope filters by created_at" do
    old = Version.create!(versionable: @line, event: "update", created_at: 2.days.ago)
    new = Version.create!(versionable: @line, event: "update", created_at: 1.hour.ago)

    versions = Version.since(1.day.ago)
    assert_includes versions, new
    assert_not_includes versions, old
  end

  # Instance methods
  test "mark_reviewed! marks version as reviewed" do
    version = Version.create!(versionable: @line, event: "update", reviewed: false)
    version.mark_reviewed!(@admin)

    version.reload
    assert version.reviewed?
    assert_not_nil version.reviewed_at
    assert_equal @admin, version.reviewed_by
  end

  test "changes_summary for create event" do
    version = Version.new(event: "create")
    assert_equal "Record created", version.changes_summary
  end

  test "changes_summary for destroy event" do
    version = Version.new(event: "destroy")
    assert_equal "Record deleted", version.changes_summary
  end

  test "changes_summary for update with few fields" do
    version = Version.new(
      event: "update",
      changes_data: {
        "iast" => { "before" => "old", "after" => "new" },
        "raw_line" => { "before" => "a", "after" => "b" }
      }
    )
    assert_equal "Iast, Raw line changed", version.changes_summary
  end

  test "changes_summary for update with many fields" do
    version = Version.new(
      event: "update",
      changes_data: {
        "field1" => {},
        "field2" => {},
        "field3" => {},
        "field4" => {}
      }
    )
    assert_equal "4 fields changed", version.changes_summary
  end

  test "changes_summary for empty changes" do
    version = Version.new(event: "update", changes_data: {})
    assert_equal "No changes", version.changes_summary
  end

  test "editor_name returns user email when user present" do
    version = Version.new(user: @admin)
    assert_equal @admin.email, version.editor_name
  end

  test "editor_name returns System when no user" do
    version = Version.new(user: nil)
    assert_equal "System", version.editor_name
  end

  test "record_label for Line returns locus" do
    version = Version.new(versionable: @line)
    assert_equal @line.locus, version.record_label
  end

  test "record_label for deleted record returns ID" do
    version = Version.new(versionable_type: "Line", versionable_id: 99999)
    assert_equal "Line #99999", version.record_label
  end

  # Soft delete (trash bin) functionality
  test "kept scope returns only non-discarded versions" do
    kept = Version.create!(versionable: @line, event: "update", discarded_at: nil)
    discarded = Version.create!(versionable: @line, event: "update", discarded_at: Time.current)

    assert_includes Version.kept, kept
    assert_not_includes Version.kept, discarded
  end

  test "discarded scope returns only discarded versions" do
    kept = Version.create!(versionable: @line, event: "update", discarded_at: nil)
    discarded = Version.create!(versionable: @line, event: "update", discarded_at: Time.current)

    assert_includes Version.discarded, discarded
    assert_not_includes Version.discarded, kept
  end

  test "discard sets discarded_at to current time" do
    version = Version.create!(versionable: @line, event: "update")
    assert_nil version.discarded_at

    freeze_time do
      version.discard
      assert_equal Time.current, version.discarded_at
    end
  end

  test "restore clears discarded_at" do
    version = Version.create!(versionable: @line, event: "update", discarded_at: Time.current)
    assert_not_nil version.discarded_at

    version.restore
    assert_nil version.discarded_at
  end

  test "discarded? returns true for discarded versions" do
    version = Version.new(discarded_at: Time.current)
    assert version.discarded?
  end

  test "discarded? returns false for non-discarded versions" do
    version = Version.new(discarded_at: nil)
    assert_not version.discarded?
  end

  test "unreviewed scope excludes discarded versions" do
    unreviewed_kept = Version.create!(versionable: @line, event: "update", reviewed: false, discarded_at: nil)
    unreviewed_discarded = Version.create!(versionable: @line, event: "update", reviewed: false, discarded_at: Time.current)
    reviewed_kept = Version.create!(versionable: @line, event: "update", reviewed: true, discarded_at: nil)

    assert_includes Version.unreviewed, unreviewed_kept
    assert_not_includes Version.unreviewed, unreviewed_discarded
    assert_not_includes Version.unreviewed, reviewed_kept
  end
end
