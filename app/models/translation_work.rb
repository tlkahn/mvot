class TranslationWork < ApplicationRecord
  belongs_to :work, optional: true
  has_many :translations, dependent: :restrict_with_error

  validates :language, presence: true

  # Load languages from centralized config
  LANGUAGES = YAML.load_file(Rails.root.join("config/languages.yml")).transform_keys(&:to_s).freeze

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
