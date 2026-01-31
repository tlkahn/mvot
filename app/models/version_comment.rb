class VersionComment < ApplicationRecord
  belongs_to :version
  belongs_to :user

  validates :body, presence: true

  scope :recent, -> { order(created_at: :asc) }
end
