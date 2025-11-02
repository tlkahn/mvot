class Translation < ApplicationRecord
  belongs_to :line, counter_cache: true
  belongs_to :translation_work, optional: true

  validates :content, presence: true

  # Language is now derived from translation_work if present
  before_validation :set_language_from_work, if: -> { translation_work.present? }

  # Scope for ordering translations by display_order
  scope :ordered, -> { order(:display_order, :created_at) }
  scope :by_language, ->(lang) { where(language: lang) }

  # Common language codes
  LANGUAGES = {
    "en" => "English",
    "sa" => "Sanskrit",
    "de" => "German",
    "fr" => "French",
    "es" => "Spanish",
    "it" => "Italian",
    "hi" => "Hindi"
  }.freeze

  def language_name
    LANGUAGES[language] || language
  end

  # Delegations to translation_work
  def translator
    translation_work&.translator || author
  end

  def publication
    translation_work&.publication || source
  end

  private

  def set_language_from_work
    self.language = translation_work.language
  end
end
