class Item < ApplicationRecord
  belongs_to :original
  validates :form, :lemma, :pos, :gram, :gloss, :seq, presence: true
end
