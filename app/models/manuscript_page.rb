# One image of a manuscript, as sharada-htr read it. `rotation` is the turn, in degrees clockwise, that makes it upright.
class ManuscriptPage < ApplicationRecord
  # The name of an image file is the SHA-256 hash of the image. The address of an image takes only such names.
  IMAGE = /\A\h{64}\.(jpg|png)\z/

  belongs_to :manuscript
  has_many :lines, -> { order(:position) }, class_name: "ManuscriptLine", inverse_of: :page

  validates :image, format: IMAGE

  # Next to the data and not in the checkout: the repository is public.
  def self.image_dir = Pathname(File.expand_path(connection_db_config.database, Rails.root)).dirname.join("manuscripts")
  def image_file = self.class.image_dir.join(image)
end
