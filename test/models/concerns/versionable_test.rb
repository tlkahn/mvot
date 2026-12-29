require "test_helper"

class VersionableTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    @admin = users(:admin)
    @work = works(:one)
    @line = lines(:one)
    Thread.current[:version_user] = @admin
  end

  teardown do
    Thread.current[:version_user] = nil
  end

  # Class configuration
  test "Line has versioned_fields configured" do
    assert_equal %w[raw_line iast translation_en critical_apparatus], Line.versioned_fields
  end

  test "Item has versioned_fields configured" do
    assert_equal %w[form lemma pos gram gloss notes], Item.versioned_fields
  end

  test "Reading has versioned_fields configured" do
    assert_equal %w[lemma_text reading_text editorial_notes], Reading.versioned_fields
  end

  test "Translation has versioned_fields configured" do
    assert_equal %w[content], Translation.versioned_fields
  end

  test "Original has versioned_fields configured" do
    assert_equal %w[original], Original.versioned_fields
  end

  # Version creation on create
  test "creates version when record is created" do
    assert_difference "Version.count", 1 do
      Line.create!(work: @work, locus: "test.1", raw_line: "test line")
    end

    version = Version.last
    assert_equal "create", version.event
    assert_equal @admin, version.user
  end

  test "create version includes initial values in changes_data" do
    line = Line.new(work: @work, locus: "test.2", raw_line: "test line", iast: "test iast")
    line.skip_iast_sync = true
    line.save!

    version = Version.last
    assert_equal "create", version.event
    assert_includes version.changes_data.keys, "raw_line"
    assert_includes version.changes_data.keys, "iast"
    assert_nil version.changes_data["raw_line"]["before"]
    assert_equal "test line", version.changes_data["raw_line"]["after"]
  end

  test "saving a record enqueues no job" do
    assert_no_enqueued_jobs do
      Line.create!(work: @work, locus: "test.nojob", raw_line: "test line")
    end
  end

  # Version creation on update
  test "creates version when versioned field is updated" do
    assert_difference "Version.count", 1 do
      @line.update!(iast: "new iast value")
    end

    version = Version.last
    assert_equal "update", version.event
    assert_equal @admin, version.user
  end

  test "update version includes before and after values" do
    original_iast = @line.iast
    @line.update!(iast: "new iast value")

    version = Version.last
    assert_equal original_iast, version.changes_data["iast"]["before"]
    assert_equal "new iast value", version.changes_data["iast"]["after"]
  end

  test "does not create version when non-versioned field is updated" do
    assert_no_difference "Version.count" do
      @line.update!(meta: { "test" => "value" })
    end
  end

  test "creates version only for versioned fields when multiple fields updated" do
    @line.update!(iast: "new iast", meta: { "test" => "value" })

    version = Version.last
    assert_includes version.changes_data.keys, "iast"
    assert_not_includes version.changes_data.keys, "meta"
  end

  # Version creation on destroy
  test "creates version when record is destroyed" do
    line = Line.create!(work: @work, locus: "destroy.1", raw_line: "to be destroyed")
    VersionComment.delete_all
    Version.delete_all # Clear create version

    assert_difference "Version.count", 1 do
      line.destroy!
    end

    version = Version.last
    assert_equal "destroy", version.event
    assert_equal @admin, version.user
  end

  test "destroy version includes object_snapshot" do
    line = Line.new(
      work: @work,
      locus: "destroy.2",
      raw_line: "destroy test",
      iast: "iast value",
      translation_en: "translation"
    )
    line.skip_iast_sync = true
    line.save!
    VersionComment.delete_all
    Version.delete_all

    line.destroy!

    version = Version.last
    assert_equal "destroy test", version.object_snapshot["raw_line"]
    assert_equal "iast value", version.object_snapshot["iast"]
    assert_equal "translation", version.object_snapshot["translation_en"]
  end

  # User tracking
  test "version user is set from Thread.current" do
    @line.update!(iast: "new value")

    version = Version.last
    assert_equal @admin, version.user
  end

  test "version user is nil when Thread.current has no user" do
    Thread.current[:version_user] = nil
    @line.update!(iast: "new value")

    version = Version.last
    assert_nil version.user
  end

  # version_history method
  test "version_history returns versions in descending order" do
    @line.update!(iast: "first update")
    @line.update!(iast: "second update")

    history = @line.version_history
    assert history.first.created_at > history.second.created_at
  end

  # previous_version method
  test "previous_version returns second most recent version" do
    @line.update!(iast: "first update")
    first_version = Version.last
    @line.update!(iast: "second update")

    assert_equal first_version, @line.previous_version
  end

  # revert_to! method
  test "revert_to! restores values from update version" do
    original_iast = @line.iast
    @line.update!(iast: "new iast")
    version = Version.last

    @line.revert_to!(version)

    assert_equal original_iast, @line.reload.iast
  end

  test "revert_to! raises error for version from different record" do
    other_line = Line.create!(work: @work, locus: "other", raw_line: "other")
    other_line.update!(iast: "something")
    other_version = Version.last

    assert_raises ArgumentError do
      @line.revert_to!(other_version)
    end
  end

  test "revert_to! raises error for create version" do
    line = Line.create!(work: @work, locus: "revert.1", raw_line: "test")
    create_version = Version.last

    assert_raises ArgumentError do
      line.revert_to!(create_version)
    end
  end

  # Integration tests
  test "Item versioning works" do
    original = originals(:one)
    item = original.items.create!(
      seq: 99,
      form: "test_form",
      lemma: "test_lemma",
      pos: "n",
      gram: "nom.sg",
      gloss: "test"
    )

    assert_difference "Version.count", 1 do
      item.update!(gloss: "updated gloss")
    end

    version = Version.last
    assert_equal "Item", version.versionable_type
    assert_includes version.changes_data.keys, "gloss"
  end

  test "Reading versioning works" do
    reading = readings(:one)

    assert_difference "Version.count", 1 do
      reading.update!(editorial_notes: "new notes")
    end

    version = Version.last
    assert_equal "Reading", version.versionable_type
    assert_includes version.changes_data.keys, "editorial_notes"
  end
end
