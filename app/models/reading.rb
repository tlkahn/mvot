class Reading < ApplicationRecord
  include Versionable
  versions :lemma_text, :reading_text, :editorial_notes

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
  scope :by_position, -> { order(arel_table[:lemma_occurrence].asc.nulls_last, :id) }
  scope :with_pdf_link, -> { where.not(pdf_link: nil) }
  scope :with_pdf_url_containing, ->(pattern) { where("instr(pdf_link->>'url', ?)", pattern) }

  # PDF link query class methods
  def self.pdf_url_contains?(pattern)
    with_pdf_url_containing(pattern).exists?
  end

  def self.unique_pdf_urls
    with_pdf_link.pluck(Arel.sql("pdf_link->>'url'")).compact.uniq
  end

  def self.count_by_pdf_url
    with_pdf_link.group(Arel.sql("pdf_link->>'url'")).count
  end

  def pdf_url
    return nil if pdf_link.blank?

    link_data = pdf_link.is_a?(String) ? JSON.parse(pdf_link) : pdf_link
    link_data["url"]
  end

  # The lines of the manuscript that hold the verse, in the order of the text. None if they are not imported.
  def manuscript_lines
    line.manuscript_lines.select { |manuscript_line| manuscript_line.page.manuscript_id == manuscript_id }
  end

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

  # === Editorial Notes Generation ===

  # Generate editorial notes for this reading using AI
  # @param stream [Boolean] whether to use streaming
  # @param stub [Boolean] whether to use stubbed response
  # @param persist [Boolean] whether to save to database (default: false)
  # @param append [Boolean] whether to append to existing notes (default: false)
  # @return [String] the generated notes
  def generate_editorial_notes!(stream: true, stub: nil, persist: false, append: false, &block)
    variants = reading_variants_for_lemma
    writer = PhilologicalNotesWriter.new(variants, line: line)

    notes = writer.write(stream: stream, stub: stub, &block)

    if persist
      new_notes = append && editorial_notes.present? ? "#{editorial_notes}\n\n---\n\n#{notes}" : notes
      update!(editorial_notes: new_notes)
    end

    notes
  end

  # Generate editorial notes and populate all sibling readings in the same variant
  # Skips if any reading in the variant already has notes (unless force: true)
  # @param stream [Boolean] whether to use streaming
  # @param stub [Boolean] whether to use stubbed response
  # @param force [Boolean] whether to regenerate even if notes exist
  # @return [String, nil] the generated notes, or nil if skipped
  def generate_editorial_notes_for_variant!(stream: true, stub: nil, force: false, &block)
    # Skip if any sibling already has notes (unless force)
    if !force && variant_has_editorial_notes?
      Rails.logger.info "Skipping editorial notes generation - variant already has notes"
      return nil
    end

    variants = reading_variants_for_lemma
    writer = PhilologicalNotesWriter.new(variants, line: line)

    notes = writer.write(stream: stream, stub: stub, &block)

    # Save notes only to the first sibling reading (primary reading in the variant)
    primary_reading_in_variant.update!(editorial_notes: notes)

    notes
  end

  # Check if any reading in this variant group has editorial notes
  # @return [Boolean]
  def variant_has_editorial_notes?
    sibling_readings_in_variant.any? { |r| r.editorial_notes.present? }
  end

  # Get all readings that share the same lemma_text on the same line
  # This includes readings with different reading_text values
  # @return [ActiveRecord::Relation<Reading>]
  def related_variant_readings
    line.readings.where(lemma_text: lemma_text)
  end

  # Get all readings that share both lemma_text AND reading_text on the same line
  # These are "sibling" readings from different manuscripts attesting the same variant
  # @return [ActiveRecord::Relation<Reading>]
  def sibling_readings_in_variant
    line.readings.where(lemma_text: lemma_text, reading_text: reading_text)
  end

  # Get the primary reading in this variant group (lowest ID)
  # @return [Reading]
  def primary_reading_in_variant
    sibling_readings_in_variant.order(:id).first
  end

  # Check if this reading is the primary one in its variant group
  # @return [Boolean]
  def primary_reading_in_variant?
    id == primary_reading_in_variant.id
  end

  # Get ReadingVariant objects for all variants of this lemma
  # @return [Array<ReadingVariant>]
  def reading_variants_for_lemma
    ReadingVariant.group_readings(related_variant_readings, line: line)
  end
end
