class Manuscript < ApplicationRecord
  belongs_to :work
  has_many :readings, dependent: :destroy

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
end
