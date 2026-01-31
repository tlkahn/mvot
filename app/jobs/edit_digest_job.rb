class EditDigestJob < ApplicationJob
  queue_as :default

  DIGEST_TYPES = %w[daily weekly].freeze

  def perform(digest_type = "daily")
    raise ArgumentError, "Invalid digest type: #{digest_type}" unless DIGEST_TYPES.include?(digest_type)

    since_time = digest_type == "daily" ? 24.hours.ago : 7.days.ago
    versions = Version.since(since_time).recent

    return if versions.empty?

    case digest_type
    when "daily"
      send_daily_digests(versions)
    when "weekly"
      send_weekly_digests(versions)
    end
  end

  private

  def send_daily_digests(versions)
    User.admins_wanting_daily_digest.find_each do |admin|
      versions_for_admin = filter_admin_versions(versions, admin)
      next if versions_for_admin.empty?

      AdminMailer.daily_digest(admin, versions_for_admin).deliver_later
      admin.update_column(:last_edit_digest_sent_at, Time.current)
    end
  end

  def send_weekly_digests(versions)
    User.admins_wanting_weekly_digest.find_each do |admin|
      versions_for_admin = filter_admin_versions(versions, admin)
      next if versions_for_admin.empty?

      AdminMailer.weekly_digest(admin, versions_for_admin).deliver_later
      admin.update_column(:last_edit_digest_sent_at, Time.current)
    end
  end

  def filter_admin_versions(versions, admin)
    versions.reject { |v| v.user_id == admin.id }
  end
end
