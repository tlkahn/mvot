class Line < ApplicationRecord
  has_many :originals, -> { order(:seq) }, dependent: :destroy
  validates :work, :raw_line, presence: true
end
