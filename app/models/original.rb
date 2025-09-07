class Original < ApplicationRecord
  belongs_to :line
  has_many :items, -> { order(:seq) }, dependent: :destroy
  validates :original, :seq, presence: true
end
