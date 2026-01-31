class Original < ApplicationRecord
  include Versionable
  versions :original

  belongs_to :line, counter_cache: true
  has_many :items, -> { order(:seq) }, dependent: :destroy
  validates :original, :seq, presence: true
end
