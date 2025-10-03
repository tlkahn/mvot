class SanskritFragment < ApplicationRecord
  validates :text, :text_hash, presence: true
  validates :text_hash, uniqueness: true

  before_validation :generate_text_hash, if: -> { text.present? && text_hash.blank? }

  # Find or create a cached fragment for the given text
  def self.find_or_analyze(text)
    normalized_text = text.strip
    hash = generate_hash(normalized_text)

    # Try to find existing cached analysis
    fragment = find_by(text_hash: hash)
    return fragment if fragment

    # Analyze and cache
    analyzer = SanskritAnalyzer.new(normalized_text)
    raw_analysis = analyzer.analyze
    payload = analyzer.parse_analysis(raw_analysis)

    create!(
      text: normalized_text,
      text_hash: hash,
      analysis_data: payload
    )
  rescue StandardError => e
    Rails.logger.error "Failed to analyze fragment: #{e.message}"
    nil
  end

  # Generate SHA256 hash of normalized text
  # Uses Unicode normalization (NFC) for consistent Devanagari representation
  def self.generate_hash(text)
    normalized = text.strip.unicode_normalize(:nfc)
    Digest::SHA256.hexdigest(normalized)
  end

  private

  def generate_text_hash
    self.text_hash = self.class.generate_hash(text)
  end
end
