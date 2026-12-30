class Manuscript < ApplicationRecord
  belongs_to :work
  has_many :readings, dependent: :destroy
  has_many :lacunae, class_name: "Lacuna"
  has_many :pages, -> { order(:number) }, class_name: "ManuscriptPage"

  # Enums for controlled vocabulary
  enum :completeness, { complete: "complete", incomplete: "incomplete" }, default: :incomplete
  enum :condition, { good: "good", fair: "fair", poor: "poor" }, default: :good

  # Validations
  validates :work, presence: true

  # Helper methods for identifiers JSONB field
  def add_identifier(type:, value:, source: nil)
    self.identifiers ||= {}
    self.identifiers["items"] ||= []
    self.identifiers["items"] << { "type" => type, "value" => value, "source" => source }
  end

  def find_identifier(type)
    return nil unless identifiers.present? && identifiers["items"].present?
    identifiers["items"].find { |id| id["type"] == type }
  end

  def primary_identifier
    return nil unless identifiers.present? && identifiers["items"].present?
    identifiers["items"].first&.dig("value")
  end

  # Generate siglum for this manuscript (MS identifier)
  # Returns the base siglum without witness type markers
  def siglum
    find_identifier("siglum")&.dig("value") ||
      primary_identifier ||
      "MS#{id}"
  end

  # Sanitized siglum: strips all non-alphanumeric characters
  # "S. 617" → "S617", "NS-123" → "NS123"
  def sanitized_siglum
    sig = siglum
    return nil if sig.blank?

    sig.gsub(/[^a-zA-Z0-9]/, "")
  end

  # Generate LaTeX command alias from siglum
  # Converts each digit to a word: "NS617" → "NSsixoneseven", "K1" → "Kone"
  def latex_alias
    sig = sanitized_siglum
    return nil if sig.blank?

    # Convert all digits to words
    sig.gsub(/\d/) { |digit| digit_to_word(digit.to_i) }
  end

  # Generate LaTeX display format for siglum
  # Uses sanitized siglum with subscript format
  # "S617" → "\textrm{S$_{617}$}\xspace"
  # "NS617" → "\textrm{NS$_{617}$}\xspace"
  def latex_display
    sig = sanitized_siglum
    return nil if sig.blank?

    # Extract base (letters) and numeric part for subscript format
    if sig =~ /^([A-Z]+)(\d+)$/i
      base = $1
      number = $2
      "\\textrm{#{base}$_{#{number}}$}\\xspace"
    else
      # For non-numeric sigla, use textsc format
      "\\textrm{\\textsc{#{sig}}}\\xspace"
    end
  end

  private

  # Convert single digit (0-9) to word
  def digit_to_word(digit)
    %w[zero one two three four five six seven eight nine][digit]
  end
end
