class Reading < ApplicationRecord
  belongs_to :manuscript
  belongs_to :line

  # Enums following TEI @cert and witness classification
  enum :certainty, {
    certain: "certain",
    probable: "probable",
    uncertain: "uncertain",
    illegible: "illegible"
  }, default: :certain

  enum :witness_type, {
    primary: "primary",           # Main text (ante correctionem if corrections exist)
    corrected: "corrected",       # Post correctionem
    marginal: "marginal",         # Marginal annotation
    interlinear: "interlinear"    # Interlinear gloss
  }, default: :primary

  # Validations
  validates :manuscript, :line, :lemma_text, :reading_text, presence: true
  validates :lemma_occurrence, numericality: { only_integer: true, greater_than_or_equal_to: 0 }, allow_nil: true

  # Scopes
  scope :by_position, -> { order(:lemma_occurrence, :id) }

  # Generate siglum for this reading (MS identifier + witness type marker)
  def siglum
    base = manuscript.siglum

    case witness_type
    when "corrected"
      "#{base}²"  # Superscript 2 indicates correction
    when "marginal"
      "#{base}ᵐ"  # Superscript m for marginal
    when "interlinear"
      "#{base}ⁱ"  # Superscript i for interlinear
    else
      base
    end
  end

  # TEI-style certainty indicator
  def certainty_symbol
    case certainty
    when "certain" then ""
    when "probable" then "(?)"
    when "uncertain" then "(?!)"
    when "illegible" then "†"
    end
  end

  # Format for critical apparatus display
  # Example: "N2 vidyāyābhava°"
  def apparatus_entry
    "#{siglum} #{reading_text}#{certainty_symbol}"
  end

  # Generate Skim deep link URL
  def skim_url
    return nil if pdf_link.blank?

    # Handle double-encoded JSON (pdf_link stored as string instead of hash)
    link_data = pdf_link.is_a?(String) ? JSON.parse(pdf_link) : pdf_link

    return nil if link_data["url"].blank?

    base_url = link_data["url"]

    # If URL already contains page/point parameters, return as-is
    return base_url if base_url.include?("#page=")

    # Otherwise, build URL from separate page/point fields
    page = link_data["page"]
    point = link_data["point"] # [x, y]

    if page && point.is_a?(Array) && point.size == 2
      "#{base_url}#page=#{page}&point=#{point[0]},#{point[1]}"
    elsif page
      "#{base_url}#page=#{page}"
    else
      base_url
    end
  end

  # Set PDF link data
  def set_pdf_link(url:, page: nil, x: nil, y: nil)
    self.pdf_link = {
      "url" => url,
      "page" => page,
      "point" => (x && y) ? [ x, y ] : nil
    }.compact
  end

  # Find position of lemma in line text
  def lemma_position_in_line
    return nil if line.raw_line.blank?

    occurrences = line.raw_line.enum_for(:scan, lemma_text).map { Regexp.last_match.begin(0) }
    return nil if occurrences.empty?

    if lemma_occurrence
      occurrences[lemma_occurrence]
    else
      occurrences.first
    end
  end
end
