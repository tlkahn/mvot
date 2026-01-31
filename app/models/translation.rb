class Translation < ApplicationRecord
  include Versionable
  versions :content

  belongs_to :line, counter_cache: true
  belongs_to :translation_work, optional: true

  validates :content, presence: true

  # Scope for ordering translations by display_order
  scope :ordered, -> { order(:display_order, :created_at) }

  # Load languages from centralized config
  LANGUAGES = YAML.load_file(Rails.root.join("config/languages.yml")).transform_keys(&:to_s).freeze

  # Delegations to translation_work for metadata
  def language
    translation_work&.language
  end

  def language_name
    translation_work&.language_name
  end

  def translator
    translation_work&.translator
  end

  def publication
    translation_work&.publication
  end
end
