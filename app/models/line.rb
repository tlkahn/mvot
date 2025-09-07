class Line < ApplicationRecord
  belongs_to :work
  has_many :originals, -> { order(:seq) }, dependent: :destroy
  validates :raw_line, presence: true
end
