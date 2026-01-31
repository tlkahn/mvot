module Versionable
  extend ActiveSupport::Concern

  included do
    has_many :versions, as: :versionable, dependent: :destroy

    class_attribute :versioned_fields, default: []

    after_create :create_version_on_create
    after_update :create_version_on_update
    before_destroy :create_version_on_destroy
  end

  class_methods do
    def versions(*fields)
      self.versioned_fields = fields.map(&:to_s)
    end
  end

  def version_history
    versions.recent
  end

  def previous_version
    versions.recent.second
  end

  def revert_to!(version)
    raise ArgumentError, "Version does not belong to this record" unless version.versionable == self

    case version.event
    when "create"
      raise ArgumentError, "Cannot revert to create version"
    when "destroy"
      version.object_snapshot.each do |field, value|
        send("#{field}=", value) if respond_to?("#{field}=")
      end
    when "update"
      version.changes_data.each do |field, change|
        send("#{field}=", change["before"]) if respond_to?("#{field}=")
      end
    end

    save!
  end

  private

  def create_version_on_create
    create_version("create", snapshot_for_create)
  end

  def create_version_on_update
    return if versioned_changes.empty?

    create_version("update", versioned_changes)
  end

  def create_version_on_destroy
    create_version("destroy", {}, object_snapshot: snapshot_for_destroy)
  end

  def create_version(event, changes_data, object_snapshot: {})
    version = versions.create!(
      user: version_user,
      event: event,
      changes_data: changes_data,
      object_snapshot: object_snapshot
    )

    notify_admins_of_version(version) if version.persisted?
  end

  def version_user
    Thread.current[:version_user]
  end

  def versioned_changes
    return {} unless self.class.versioned_fields.any?

    saved_changes.slice(*self.class.versioned_fields).transform_values do |values|
      { "before" => values[0], "after" => values[1] }
    end
  end

  def snapshot_for_create
    return {} unless self.class.versioned_fields.any?

    self.class.versioned_fields.each_with_object({}) do |field, hash|
      value = send(field)
      hash[field] = { "before" => nil, "after" => value } if value.present?
    end
  end

  def snapshot_for_destroy
    return {} unless self.class.versioned_fields.any?

    self.class.versioned_fields.each_with_object({}) do |field, hash|
      hash[field] = send(field)
    end
  end

  def notify_admins_of_version(version)
    AdminNotificationJob.perform_later(version.id)
  rescue StandardError => e
    Rails.logger.error "Failed to enqueue admin notification: #{e.message}"
  end
end
