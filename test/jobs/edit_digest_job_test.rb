require "test_helper"

class EditDigestJobTest < ActiveJob::TestCase
  include ActionMailer::TestHelper

  setup do
    @admin = users(:admin)
    @verified_user = users(:verified_user)
    @line = lines(:one)
  end

  # === Daily Digest ===

  test "daily digest sends to admins wanting daily digest" do
    @admin.update!(edit_notification_preference: "daily_digest")

    # Create a recent version
    Thread.current[:version_user] = @verified_user
    @line.update!(iast: "test update")
    Thread.current[:version_user] = nil

    assert_enqueued_emails 1 do
      EditDigestJob.perform_now("daily")
    end
  end

  test "daily digest updates last_edit_digest_sent_at" do
    @admin.update!(edit_notification_preference: "daily_digest", last_edit_digest_sent_at: nil)

    Thread.current[:version_user] = @verified_user
    @line.update!(iast: "test update")
    Thread.current[:version_user] = nil

    EditDigestJob.perform_now("daily")

    @admin.reload
    assert_not_nil @admin.last_edit_digest_sent_at
  end

  test "daily digest does not send when no versions in time range" do
    @admin.update!(edit_notification_preference: "daily_digest")

    # Delete all recent versions (first delete comments, then versions)
    recent_version_ids = Version.where("created_at >= ?", 24.hours.ago).pluck(:id)
    VersionComment.where(version_id: recent_version_ids).delete_all
    Version.where(id: recent_version_ids).delete_all

    assert_no_enqueued_emails do
      EditDigestJob.perform_now("daily")
    end
  end

  test "daily digest excludes edits made by the receiving admin" do
    @admin.update!(edit_notification_preference: "daily_digest")

    # Create version by the admin themselves
    Thread.current[:version_user] = @admin
    @line.update!(iast: "admin update")
    Thread.current[:version_user] = nil

    # Delete any versions from other users (first delete comments, then versions)
    other_user_version_ids = Version.where.not(user: @admin).where("created_at >= ?", 24.hours.ago).pluck(:id)
    VersionComment.where(version_id: other_user_version_ids).delete_all
    Version.where(id: other_user_version_ids).delete_all

    assert_no_enqueued_emails do
      EditDigestJob.perform_now("daily")
    end
  end

  test "daily digest does not send to admins wanting immediate notifications" do
    @admin.update!(edit_notification_preference: "immediate")

    Thread.current[:version_user] = @verified_user
    @line.update!(iast: "test update")
    Thread.current[:version_user] = nil

    assert_no_enqueued_emails do
      EditDigestJob.perform_now("daily")
    end
  end

  # === Weekly Digest ===

  test "weekly digest sends to admins wanting weekly digest" do
    @admin.update!(edit_notification_preference: "weekly_digest")

    Thread.current[:version_user] = @verified_user
    @line.update!(iast: "test update")
    Thread.current[:version_user] = nil

    assert_enqueued_emails 1 do
      EditDigestJob.perform_now("weekly")
    end
  end

  test "weekly digest includes versions from past 7 days" do
    @admin.update!(edit_notification_preference: "weekly_digest")

    # Create a version from 3 days ago
    version = Version.create!(
      versionable: @line,
      user: @verified_user,
      event: "update",
      changes_data: { "iast" => { "before" => "old", "after" => "new" } },
      created_at: 3.days.ago
    )

    assert_enqueued_emails 1 do
      EditDigestJob.perform_now("weekly")
    end
  end

  test "weekly digest does not send to admins wanting daily digest" do
    @admin.update!(edit_notification_preference: "daily_digest")

    Thread.current[:version_user] = @verified_user
    @line.update!(iast: "test update")
    Thread.current[:version_user] = nil

    assert_no_enqueued_emails do
      EditDigestJob.perform_now("weekly")
    end
  end

  # === Error Handling ===

  test "raises error for invalid digest type" do
    assert_raises ArgumentError do
      EditDigestJob.perform_now("invalid")
    end
  end

  test "handles empty versions gracefully" do
    @admin.update!(edit_notification_preference: "daily_digest")
    VersionComment.delete_all
    Version.delete_all

    assert_nothing_raised do
      EditDigestJob.perform_now("daily")
    end
  end
end
