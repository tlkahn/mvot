class Lemma < ApplicationRecord
  validates :lemma, presence: true, uniqueness: true

  has_many :items, primary_key: :lemma, foreign_key: :lemma
end
