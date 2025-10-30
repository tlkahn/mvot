class Work < ApplicationRecord
  has_many :lines, dependent: :destroy
  validates :name, presence: true
  validates :slug, uniqueness: true, allow_blank: true

  enum :visibility, { free: 0, premium: 1, hidden: 2 }, default: :free

  CATEGORIES = [
    "Veda",
    "Epics",
    "Purana",
    "Religious Literature",
    "Philosophy",
    "Poetry",
    "Sastra",
    "Later works"
  ].freeze

  validates :category, inclusion: { in: CATEGORIES, allow_nil: true }

  # Guest users can see first N lines of free works
  GUEST_LINE_PREVIEW_LIMIT = 10

  def subsection
    meta["subsection"]
  end

  def subsection=(value)
    self.meta = meta.merge("subsection" => value)
  end
end
