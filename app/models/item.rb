class Item < ApplicationRecord
  include Versionable
  versions :form, :lemma, :pos, :gram, :gloss, :notes

  belongs_to :original, counter_cache: true
  validates :form, :lemma, :pos, :gram, :gloss, :seq, presence: true
  scope :with_lemma, -> { joins("INNER JOIN lemmas ON lemmas.lemma = items.iast") }
  belongs_to :lemma_record,
             class_name: "Lemma",
             primary_key: :lemma,
             foreign_key: :lemma,
             optional: true

  def note = WordNote.new(self)
end
