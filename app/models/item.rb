class Item < ApplicationRecord
  belongs_to :original
  validates :form, :lemma, :pos, :gram, :gloss, :seq, presence: true
  scope :with_lemma, -> { joins("INNER JOIN lemmas ON lemmas.lemma = items.lemma") }
  belongs_to :lemma_record,
             class_name: "Lemma",
             primary_key: :lemma,
             foreign_key: :lemma,
             optional: true
end
