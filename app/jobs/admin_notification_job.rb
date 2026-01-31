class AdminNotificationJob < ApplicationJob
  queue_as :default

  def perform(version_id)
    version = Version.find_by(id: version_id)
    return unless version

    User.admins_wanting_immediate_notifications.find_each do |admin|
      next if admin.id == version.user_id

      AdminMailer.edit_notification(admin, version).deliver_later
    end
  end
end
