require "test_helper"

class AdminMailerTest < ActionMailer::TestCase
  setup do
    @admin = users(:admin)
    @line = lines(:one)
    @version = versions(:unreviewed_line_update)
  end

  # === Edit Notification ===

  test "edit_notification sends to correct recipient" do
    email = AdminMailer.edit_notification(@admin, @version)

    assert_emails 1 do
      email.deliver_now
    end

    assert_equal [ @admin.email ], email.to
    assert_equal [ "noreply@mvot.app" ], email.from
  end

  test "edit_notification has correct subject" do
    email = AdminMailer.edit_notification(@admin, @version)
    assert_match "New edit", email.subject
    assert_match @version.versionable_type, email.subject
    assert_match @version.event, email.subject
  end

  test "edit_notification contains version details" do
    email = AdminMailer.edit_notification(@admin, @version)

    assert_match @version.versionable_type, email.body.encoded
    assert_match @version.event.capitalize, email.body.encoded
    assert_match @version.editor_name, email.body.encoded
  end

  test "edit_notification contains review link" do
    email = AdminMailer.edit_notification(@admin, @version)
    assert_match "admin/versions", email.body.encoded
  end

  # === Daily Digest ===

  test "daily_digest sends to correct recipient" do
    versions = Version.recent.limit(5)
    email = AdminMailer.daily_digest(@admin, versions)

    assert_emails 1 do
      email.deliver_now
    end

    assert_equal [ @admin.email ], email.to
  end

  test "daily_digest has correct subject with count" do
    versions = Version.recent.limit(3)
    email = AdminMailer.daily_digest(@admin, versions)

    assert_match "Daily Edit Digest", email.subject
    assert_match "3 changes", email.subject
  end

  test "daily_digest groups versions by type" do
    versions = Version.recent
    email = AdminMailer.daily_digest(@admin, versions)

    # Should contain type headers
    assert_match "Line", email.body.encoded
  end

  test "daily_digest contains version summaries" do
    versions = Version.recent.limit(5)
    email = AdminMailer.daily_digest(@admin, versions)

    versions.each do |version|
      assert_match version.event.capitalize, email.body.encoded
    end
  end

  # === Weekly Digest ===

  test "weekly_digest sends to correct recipient" do
    versions = Version.recent.limit(5)
    email = AdminMailer.weekly_digest(@admin, versions)

    assert_emails 1 do
      email.deliver_now
    end

    assert_equal [ @admin.email ], email.to
  end

  test "weekly_digest has correct subject" do
    versions = Version.recent.limit(3)
    email = AdminMailer.weekly_digest(@admin, versions)

    assert_match "Weekly Edit Digest", email.subject
    assert_match "3 changes", email.subject
  end

  test "weekly_digest groups versions by type" do
    versions = Version.recent
    email = AdminMailer.weekly_digest(@admin, versions)

    # Should contain type headers
    assert_match "Line", email.body.encoded
  end

  test "weekly_digest contains review link" do
    versions = Version.recent.limit(5)
    email = AdminMailer.weekly_digest(@admin, versions)

    assert_match "admin/versions", email.body.encoded
  end
end
