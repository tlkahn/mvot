# One image of a manuscript, as sharada-htr read it. `rotation` is the turn, in degrees clockwise, that makes it upright.
class ManuscriptPage < ApplicationRecord
  # The name of an image file is the SHA-256 hash of the image. The address of an image takes only such names.
  IMAGE = /\A\h{64}\.(jpg|png)\z/

  belongs_to :manuscript
  has_many :lines, -> { order(:position) }, class_name: "ManuscriptLine", inverse_of: :page

  validates :image, format: IMAGE

  # The page before or after this one that has a verse. Blank and repeated pages have none.
  def previous_with_verse = pages_with_verses.where(number: ...number).last
  def next_with_verse = pages_with_verses.where(number: (number + 1)..).first

  # The first verse on the page. It can have started on the page before.
  def first_verse
    Line.joins(manuscript_line_places: :manuscript_line).where(manuscript_lines: { manuscript_page_id: id })
        .order("manuscript_lines.position").in_text_order.first
  end

  # Next to the data and not in the checkout: the repository is public.
  def self.image_dir = Pathname(File.expand_path(connection_db_config.database, Rails.root)).dirname.join("manuscripts")
  def image_file = self.class.image_dir.join(image)

  private

  def pages_with_verses = manuscript.pages.where(id: ManuscriptLine.joins(:places).select(:manuscript_page_id))
end
