class Work < ApplicationRecord
  has_many :lines, dependent: :destroy
  validates :name, presence: true
  validates :slug, uniqueness: true, allow_blank: true

  CATEGORIES = [
    "Veda",
    "Epics",
    "Purana",
    "Religious Literature",
    "Philosophy",
    "Poetry",
    "Sastra",
    "Material from Indonesia",
    "Later works"
  ].freeze

  validates :category, inclusion: { in: CATEGORIES, allow_nil: true }

  def subsection
    meta["subsection"]
  end

  def subsection=(value)
    self.meta = meta.merge("subsection" => value)
  end
end
