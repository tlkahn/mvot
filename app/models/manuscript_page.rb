# One image of a manuscript, as sharada-htr read it. `rotation` is the turn, in degrees clockwise, that makes it upright.
class ManuscriptPage < ApplicationRecord
  belongs_to :manuscript
  has_many :lines, -> { order(:position) }, class_name: "ManuscriptLine", inverse_of: :page
end
