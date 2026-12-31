class Work < ApplicationRecord
  has_many :lines, dependent: :destroy
  has_many :manuscripts, dependent: :destroy
  has_many :translation_works, dependent: :restrict_with_error
  belongs_to :vulgate_manuscript, class_name: "Manuscript", optional: true
  # Forms send an empty field as "".
  normalizes :slug, :category, :subcategory, with: ->(value) { value.presence }
  # The same letter can be written with one code point or with several.
  normalizes :name, with: ->(value) { value.unicode_normalize(:nfc) }

  validates :name, presence: true
  validates :slug, uniqueness: true, allow_blank: true

  enum :visibility, { free: 0, premium: 1, hidden: 2 }, default: :premium

  scope :by_name, -> { order(Arel.sql("sort_key(works.name), works.id")) }
  scope :in_list_order, -> { order(Arel.sql("category NULLS LAST, subcategory NULLS LAST")).by_name }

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

  # Nil if the name has letters that a slug cannot hold: what is left of it would fit other names too
  def self.slug_for(name)
    name.parameterize.presence unless name.match?(/[\p{L}\p{N}&&[^\p{Latin}\p{Common}]]/)
  end

  # For the file of an export, without an extension. It has no path separators and is not hidden
  def file_name
    [ slug, self.class.slug_for(name) ].compact
      .map { |text| text.gsub(/[^0-9A-Za-z.\-_]/, "_").gsub(/\.\.+/, ".").delete_prefix(".") }
      .find { |text| text.match?(/[0-9A-Za-z]/) } || "work_#{id}"
  end

  # The manuscripts with a reading in this work, by siglum: S617 before S1328
  def witnesses
    manuscripts.where(id: Reading.joins(:line).where(lines: { work_id: id }).select(:manuscript_id))
               .sort_by { |manuscript| manuscript.siglum.gsub(/\d+/) { |number| number.rjust(9, "0") } }
  end

  # The loci of first halves with a line of their own, such as "VBT 1.7ab" before "VBT 1.7"
  def first_halves = @first_halves ||= lines.where("locus LIKE '%ab'").pluck(:locus)

  def subsection
    meta["subsection"]
  end

  def subsection=(value)
    self.meta = meta.merge("subsection" => value)
  end
end
