class Version < ApplicationRecord
  belongs_to :versionable, polymorphic: true
  belongs_to :user, optional: true
  belongs_to :reviewed_by, class_name: "User", optional: true
  has_many :comments, class_name: "VersionComment", dependent: :destroy

  validates :event, presence: true, inclusion: { in: %w[create update destroy] }

  after_create_commit :broadcast_badge_update_on_create
  after_update_commit :broadcast_badge_update_on_review, if: :saved_change_to_reviewed?
  after_update_commit :broadcast_badge_update_on_discard, if: :saved_change_to_discarded_at?

  # Soft delete scopes
  scope :kept, -> { where(discarded_at: nil) }
  scope :discarded, -> { where.not(discarded_at: nil) }

  # Status scopes (unreviewed excludes discarded)
  scope :unreviewed, -> { kept.where(reviewed: false) }
  scope :reviewed, -> { where(reviewed: true) }
  scope :recent, -> { order(created_at: :desc) }
  scope :for_type, ->(type) { where(versionable_type: type) }
  scope :since, ->(time) { where("created_at >= ?", time) }

  def mark_reviewed!(admin)
    update!(
      reviewed: true,
      reviewed_at: Time.current,
      reviewed_by: admin
    )
  end

  def changes_summary
    return "Record created" if event == "create"
    return "Record deleted" if event == "destroy"

    data = changes_data.is_a?(String) ? JSON.parse(changes_data) : changes_data
    changed_fields = data.keys
    return "No changes" if changed_fields.empty?

    if changed_fields.size <= 3
      changed_fields.map(&:humanize).join(", ") + " changed"
    else
      "#{changed_fields.size} fields changed"
    end
  end

  def editor_name
    user&.email || "System"
  end

  def parsed_changes_data
    changes_data.is_a?(String) ? JSON.parse(changes_data) : (changes_data || {})
  end

  def parsed_object_snapshot
    object_snapshot.is_a?(String) ? JSON.parse(object_snapshot) : (object_snapshot || {})
  end

  def record_label
    case versionable_type
    when "Line"
      versionable&.locus || "Line ##{versionable_id}"
    when "Item"
      versionable&.form || "Item ##{versionable_id}"
    when "Reading"
      versionable&.reading_text || "Reading ##{versionable_id}"
    when "Translation"
      "Translation ##{versionable_id}"
    when "Original"
      versionable&.original || "Original ##{versionable_id}"
    else
      "#{versionable_type} ##{versionable_id}"
    end
  end

  # Soft delete methods
  def discard
    update(discarded_at: Time.current)
  end

  def restore
    update(discarded_at: nil)
  end

  def discarded?
    discarded_at.present?
  end

  private

  def broadcast_badge_update_on_create
    broadcast_badge_update
  end

  def broadcast_badge_update_on_review
    broadcast_badge_update
  end

  def broadcast_badge_update_on_discard
    broadcast_badge_update
  end

  def broadcast_badge_update
    Turbo::StreamsChannel.broadcast_replace_to(
      "versions_badge",
      target: "versions-badge",
      partial: "shared/versions_badge"
    )
  end
end
