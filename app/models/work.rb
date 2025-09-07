class Work < ApplicationRecord
  has_many :lines, dependent: :destroy
  validates :name, presence: true
  validates :slug, uniqueness: true, allow_blank: true
end
