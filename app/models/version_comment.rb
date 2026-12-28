class VersionComment < ApplicationRecord
  belongs_to :version
  belongs_to :user, optional: true

  validates :body, presence: true

  def author_name
    user&.email || "Local"
  end

  scope :recent, -> { order(created_at: :asc) }
end
