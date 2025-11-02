class TranslationWork < ApplicationRecord
  belongs_to :work, optional: true
  has_many :translations, dependent: :restrict_with_error

  validates :language, presence: true

  # Common language codes - same as Translation::LANGUAGES
  LANGUAGES = {
    "en" => "English",
    "sa" => "Sanskrit",
    "de" => "German",
    "fr" => "French",
    "es" => "Spanish",
    "it" => "Italian",
    "hi" => "Hindi"
  }.freeze

  scope :ordered_by_importance, -> { order(importance: :desc, translator: :asc) }
  scope :by_language, ->(lang) { where(language: lang) }

  def display_name
    parts = []
    parts << translator if translator.present?
    parts << publication if publication.present?
    parts << "(#{language_name})" if language.present?
    parts.join(" - ")
  end

  def language_name
    LANGUAGES[language] || language
  end
end
