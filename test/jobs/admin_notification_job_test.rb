require "test_helper"

class AdminNotificationJobTest < ActiveJob::TestCase
  include ActionMailer::TestHelper

  setup do
    @admin = users(:admin)
    @verified_user = users(:verified_user)
    @line = lines(:one)

    # Set admin to want immediate notifications
    @admin.update!(edit_notification_preference: "immediate")
  end

  test "sends notification to admins wanting immediate notifications" do
    Thread.current[:version_user] = @verified_user
    @line.update!(iast: "test update")
    version = Version.last
    Thread.current[:version_user] = nil

    assert_enqueued_emails 1 do
      AdminNotificationJob.perform_now(version.id)
    end
  end

  test "does not send notification to the user who made the edit" do
    Thread.current[:version_user] = @admin
    @line.update!(iast: "test update by admin")
    version = Version.last
    Thread.current[:version_user] = nil

    # Admin made the edit, so no notification should be sent to them
    assert_no_enqueued_emails do
      AdminNotificationJob.perform_now(version.id)
    end
  end

  test "does not send notification when admin has different preference" do
    @admin.update!(edit_notification_preference: "daily_digest")

    Thread.current[:version_user] = @verified_user
    @line.update!(iast: "test update")
    version = Version.last
    Thread.current[:version_user] = nil

    assert_no_enqueued_emails do
      AdminNotificationJob.perform_now(version.id)
    end
  end

  test "does not send notification when admin has none preference" do
    @admin.update!(edit_notification_preference: "none")

    Thread.current[:version_user] = @verified_user
    @line.update!(iast: "test update")
    version = Version.last
    Thread.current[:version_user] = nil

    assert_no_enqueued_emails do
      AdminNotificationJob.perform_now(version.id)
    end
  end

  test "handles missing version gracefully" do
    assert_nothing_raised do
      AdminNotificationJob.perform_now(99999)
    end
  end

  test "sends to multiple admins wanting immediate notifications" do
    # Create another admin wanting immediate notifications
    second_admin = User.create!(
      email: "second_admin@example.com",
      password: "password123",
      role: :admin,
      edit_notification_preference: "immediate"
    )

    Thread.current[:version_user] = @verified_user
    @line.update!(iast: "test update")
    version = Version.last
    Thread.current[:version_user] = nil

    assert_enqueued_emails 2 do
      AdminNotificationJob.perform_now(version.id)
    end
  end
end
