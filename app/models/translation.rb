class Translation < ApplicationRecord
  belongs_to :line, counter_cache: true

  validates :content, presence: true
  validates :language, presence: true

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
end
