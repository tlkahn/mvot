class Original < ApplicationRecord
  belongs_to :line, counter_cache: true
  has_many :items, -> { order(:seq) }, dependent: :destroy
  validates :original, :seq, presence: true
end
