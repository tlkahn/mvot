require "rbai"

class Line < ApplicationRecord
  belongs_to :work, counter_cache: true
  has_many :originals, -> { order(:seq) }, dependent: :destroy
  has_many :translations, dependent: :destroy
  has_many :readings, dependent: :destroy
  has_many :witnessed_by_manuscripts, through: :readings, source: :manuscript
  accepts_nested_attributes_for :translations, allow_destroy: true, reject_if: :all_blank
  validates :raw_line, presence: true
  validate :validate_critical_apparatus_schema
  before_validation :parse_critical_apparatus_markdown

  APPARATUS_SCHEMA = JSON.parse(
    File.read(Rails.root.join("config", "schemas", "critical_apparatus.json"))
  ).freeze

  SCRIPT_FIELDS = {
    devanagari: { field: :raw_line, label: "Devanagari" },
    iast: { field: :iast, label: "IAST" },
    sharada: { field: :sharada, label: "Sharada" }
  }.freeze

  # Map of item script fields to their target transliteration script names
  # Add new entries here as you add more script fields to the Item model
  ITEM_SCRIPT_FIELDS = {
    iast: "IAST",
    sharada: "Sharada"
    # Future additions:
    # grantha: "Grantha",
    # bengali: "Bengali",
    # etc.
  }.freeze

  # Map of line-level script fields to their target transliteration script names
  # Add new entries here as you add more script fields to the Line model
  LINE_SCRIPT_FIELDS = {
    iast: "IAST",
    sharada: "Sharada"
    # Future additions:
    # grantha: "Grantha",
    # bengali: "Bengali",
    # etc.
  }.freeze

  def analyze
    analyzer.analyze
  end

  def translate!(lang: "en")
    translation = analyzer.translate(lang: lang)
    update!(translation_en: translation) if lang == "en"
    translation
  end

  def ingest_analysis!(json_str)
    Rails.logger.level = 0  # Enable debug level logging
    payload = analyzer.parse_analysis(json_str)

    ActiveRecord::Base.transaction do
      lock!
      originals.destroy_all

      payload.each_with_index do |group, oi|
        original_text = String(group.fetch("original")).strip
        items = group.fetch("items").flatten.compact

        o = originals.create!(original: original_text, seq: oi + 1)

        items.each_with_index do |it, ii|
          # Extract and validate lemma
          lemma_value = String(it.fetch("lemma")).strip
          if lemma_value.empty?
            Rails.logger.warn "Empty lemma at group #{oi} item #{ii}, using form as lemma: #{it.inspect}"
            lemma_value = String(it.fetch("form")).strip
          end

          o.items.create!(
            seq:   ii + 1,
            form:  String(it.fetch("form")).strip,
            lemma: lemma_value,
            pos:   String(it.fetch("pos")).strip,
            gram:  String(it.fetch("gram")).strip,
            gloss: String(it.fetch("gloss")).strip,
          )
        end
      end
    end

    true
  rescue JSON::ParserError => e
    errors.add(:base, "Invalid JSON: #{e.message}")
    false
  rescue KeyError, ArgumentError => e
    errors.add(:base, e.message)
    false
  end

  def analyze_and_ingest!
    raw = analyze
    ingest_analysis!(raw)
    populate_item_scripts!  # Populate IAST and Sharada for each item
  end

  def chapter
    return nil if locus.blank?

    # Extract chapter from locus format like "AbhTs 5.2" -> "5" or "AbhTs १.२" -> "1"
    # For commentary loci like "VSpkC 1.1:2", extract from root part (1.1)
    # Match either Arabic digits or Devanagari digits
    match = locus.match(/\s([०-९\d]+)\./)
    return nil unless match

    chapter_str = match[1]
    # Only transliterate if Devanagari digits are present
    chapter_str = transliterate_devanagari_digits(chapter_str) if chapter_str.match?(/[०-९]/)
    chapter_str.to_i
  end

  # Check if this line is a commentary (has colon-separated index)
  # Examples:
  #   "VSpkC 1.1:2" -> true
  #   "VSpk 1.1" -> false
  def commentary?
    return false if locus.blank?
    locus.match?(/:\d+$/)
  end

  # Get the root text locus that this commentary refers to
  # Examples:
  #   "VSpkC 1.1:2" -> "VSpk 1.1"
  #   "AbhTsC 5.2:15" -> "AbhTs 5.2"
  #   "VSpk 1.1" -> nil (not a commentary)
  def root_locus
    return nil unless commentary?

    # Remove the 'C' suffix from the abbreviation and the commentary index
    locus.sub(/C\s+([^:]+):.*$/, ' \1')
  end

  # Get the sequential index of this commentary line within its root verse
  # Examples:
  #   "VSpkC 1.1:2" -> 2
  #   "VSpkC 1.1:15" -> 15
  #   "VSpk 1.1" -> nil (not a commentary)
  def commentary_index
    return nil unless commentary?
    locus.match(/:(\d+)$/)&.[](1)&.to_i
  end

  # Get the work abbreviation from the locus
  # Examples:
  #   "VSpk 1.1" -> "VSpk"
  #   "VSpkC 1.1:2" -> "VSpkC"
  #   "AbhTs 5.2" -> "AbhTs"
  def work_abbreviation
    return nil if locus.blank?
    locus.match(/^([^\s]+)/)&.[](1)
  end

  # Get the verse reference without work abbreviation
  # Examples:
  #   "VSpk 1.1" -> "1.1"
  #   "VSpkC 1.1:2" -> "1.1:2"
  #   "AbhTs 5.2" -> "5.2"
  def verse_reference
    return nil if locus.blank?
    locus.match(/\s+(.+)$/)&.[](1)
  end

  # Convert Devanagari digits (०-९) to Arabic digits (0-9)
  def transliterate_devanagari_digits(text)
    text.tr("०-९", "0-9")
  end

  # Populate missing script fields for this line
  # Uses LINE_SCRIPT_FIELDS constant to determine which fields to populate
  def populate_missing_scripts!
    Rails.logger.info "=== Starting populate_missing_scripts! for line #{id} ==="
    Rails.logger.info "Will populate line fields: #{LINE_SCRIPT_FIELDS.keys.join(', ')}"
    Rails.logger.info "Current state: #{LINE_SCRIPT_FIELDS.keys.map { |f| "#{f}=#{send(f).inspect}" }.join(', ')}, raw_line=#{raw_line.inspect}"

    service = TransliterationService.new

    unless service.healthy?
      Rails.logger.warn "Transliteration service unavailable, skipping script population for line #{id}"
      return
    end

    Rails.logger.info "Transliteration service is healthy, proceeding with population"

    LINE_SCRIPT_FIELDS.each do |field_name, target_script|
      populate_script_field(field_name, target_script, service)
    end

    reload
    Rails.logger.info "After population: #{LINE_SCRIPT_FIELDS.keys.map { |f| "#{f}=#{send(f).inspect}" }.join(', ')}"
    Rails.logger.info "=== Finished populate_missing_scripts! for line #{id} ==="
  end

  # Populate missing script fields for all items in this line
  # Uses ITEM_SCRIPT_FIELDS constant to determine which fields to populate
  def populate_item_scripts!
    Rails.logger.info "=== Starting populate_item_scripts! for line #{id} ==="
    Rails.logger.info "Will populate item fields: #{ITEM_SCRIPT_FIELDS.keys.join(', ')}"

    service = TransliterationService.new

    unless service.healthy?
      Rails.logger.warn "Transliteration service unavailable, skipping item script population for line #{id}"
      return
    end

    total_items = originals.sum(&:items_count)
    Rails.logger.info "Transliteration service is healthy, processing #{total_items} items"

    originals.each do |original|
      original.items.each do |item|
        populate_item_script_fields(item, service)
      end
    end

    Rails.logger.info "=== Finished populate_item_scripts! for line #{id} ==="
  end

  # Group readings into ReadingVariant objects
  def reading_variants
    ReadingVariant.group_readings(readings.includes(:manuscript).by_position, line: self)
  end

  # Get unique lemma texts ordered by their position in the IAST line
  # This is used for consistent color assignment in highlights
  # @return [Array<String>] unique lemma texts in IAST position order
  def unique_lemmas_by_iast_position
    lemmas = readings.by_position.map(&:lemma_text).uniq
    return lemmas if iast.blank?

    lemmas.sort_by { |lemma| iast.index(lemma) || Float::INFINITY }
  end

  # Get reading variants sorted by their lemma's position in the IAST line
  # Variants with the same lemma appear in adjacent rows
  # @return [Array<ReadingVariant>] variants sorted by IAST position
  def reading_variants_by_iast_position
    return reading_variants if iast.blank?

    lemma_order = unique_lemmas_by_iast_position
    reading_variants.sort_by { |v| lemma_order.index(v.lemma_text) || Float::INFINITY }
  end

  # Check if a specific variant (lemma + reading combo) is adopted
  # @param lemma_text [String] the lemma text
  # @param reading_text [String] the reading text
  # @return [Boolean]
  def variant_adopted?(lemma_text, reading_text)
    adopted_variants[lemma_text] == reading_text
  end

  # Adopt a variant reading for a lemma position
  # Replaces any previously adopted reading for the same lemma
  # @param lemma_text [String] the lemma text
  # @param reading_text [String] the reading text to adopt
  def adopt_variant!(lemma_text, reading_text)
    self.adopted_variants = adopted_variants.merge(lemma_text => reading_text)
    save!
  end

  # Remove adoption for a lemma position
  # @param lemma_text [String] the lemma text to unadopt
  def unadopt_variant!(lemma_text)
    self.adopted_variants = adopted_variants.except(lemma_text)
    save!
  end

  # Get the adopted reading text for a lemma, if any
  # @param lemma_text [String] the lemma text
  # @return [String, nil] the adopted reading text, or nil if none adopted
  def adopted_reading_for(lemma_text)
    adopted_variants[lemma_text]
  end

  # Get all adopted variants as ReadingVariant objects
  # @return [Array<ReadingVariant>] adopted variants with their readings
  def adopted_reading_variants
    reading_variants.select(&:adopted?)
  end

  # Detect lemmas that overlap with each other in the IAST line
  # @return [Array<Hash>] array of overlap info hashes with :lemma1, :lemma2, :range1, :range2
  def overlapping_lemmas
    return [] if iast.blank?

    lemmas = unique_lemmas_by_iast_position
    return [] if lemmas.size < 2

    # Calculate ranges for each lemma in the IAST text
    lemma_ranges = {}
    lemmas.each do |lemma_text|
      pos = iast.index(lemma_text)
      next unless pos
      lemma_ranges[lemma_text] = pos...(pos + lemma_text.length)
    end

    # Find overlaps
    overlaps = []
    lemma_texts = lemma_ranges.keys
    lemma_texts.each_with_index do |lemma1, i|
      range1 = lemma_ranges[lemma1]
      lemma_texts[(i + 1)..].each do |lemma2|
        range2 = lemma_ranges[lemma2]
        # Check if ranges overlap (one starts before the other ends)
        if range1.begin < range2.end && range2.begin < range1.end
          overlaps << {
            lemma1: lemma1,
            lemma2: lemma2,
            range1: range1,
            range2: range2
          }
        end
      end
    end

    overlaps
  end

  # Get the next line in the work by id order
  # @return [Line, nil] the next line, or nil if this is the last line
  def next_line
    work.lines.where("id > ?", id).order(:id).first
  end

  # Get the previous line in the work by id order
  # @return [Line, nil] the previous line, or nil if this is the first line
  def previous_line
    work.lines.where("id < ?", id).order(id: :desc).first
  end

  # === Editorial Notes Generation ===

  # Generate editorial notes for all variants of a specific lemma
  # This generates notes for each unique reading_text variant of the lemma
  # Skips variant groups that already have notes on any reading (unless force: true)
  # @param lemma_text [String] the lemma text to generate notes for
  # @param stream [Boolean] whether to use streaming
  # @param stub [Boolean] whether to use stubbed response
  # @param force [Boolean] whether to regenerate even if notes exist
  # @return [String, nil] the generated notes from the first variant, or nil if skipped/not found
  def generate_editorial_notes_for_lemma(lemma_text, stream: true, stub: nil, force: false, &block)
    readings_for_lemma = readings.where(lemma_text: lemma_text)
    return nil if readings_for_lemma.empty?

    # Check if any reading for this lemma already has notes
    if !force && readings_for_lemma.any? { |r| r.editorial_notes.present? }
      Rails.logger.info "Skipping editorial notes for lemma #{lemma_text} - notes already exist"
      return nil
    end

    # Group readings by reading_text (each group is a variant)
    variant_groups = readings_for_lemma.group_by(&:reading_text)
    first_notes = nil

    variant_groups.each do |_reading_text, group_readings|
      # Use the first reading in each variant group to generate notes
      primary_reading = group_readings.min_by(&:id)
      notes = primary_reading.generate_editorial_notes_for_variant!(stream: stream, stub: stub, force: true, &block)
      first_notes ||= notes
    end

    first_notes
  end

  # Generate editorial notes for all unique lemmas in this line
  # Skips lemmas that already have notes on any reading
  # @param stream [Boolean] whether to use streaming
  # @param stub [Boolean] whether to use stubbed response
  # @param force [Boolean] whether to regenerate even if notes exist
  # @return [Hash] count of processed and skipped lemmas
  def generate_all_editorial_notes!(stream: true, stub: nil, force: false, &block)
    unique_lemmas = readings.pluck(:lemma_text).uniq
    processed = 0
    skipped = 0

    unique_lemmas.each do |lemma_text|
      result = generate_editorial_notes_for_lemma(lemma_text, stream: stream, stub: stub, force: force, &block)
      if result
        processed += 1
      else
        skipped += 1
      end
    end

    { processed: processed, skipped: skipped, total: unique_lemmas.size }
  end

  private

  def populate_script_field(field, target_script, service)
    current_value = send(field)
    Rails.logger.info "populate_script_field: field=#{field}, current_value=#{current_value.inspect}"

    if current_value.present?
      Rails.logger.info "Skipping #{field} - already has value: #{current_value}"
      return
    end

    Rails.logger.info "Attempting to transliterate #{field} from Devanagari to #{target_script}"
    Rails.logger.info "Source text (raw_line): #{raw_line}"

    begin
      transliterated = service.transliterate(raw_line, from: "Devanagari", to: target_script)
      Rails.logger.info "Transliteration successful: #{transliterated}"
      update_column(field, transliterated)
      Rails.logger.info "Successfully populated #{field} for line #{id} with: #{transliterated}"
    rescue TransliterationService::TransliterationError => e
      Rails.logger.error "Failed to transliterate line #{id} to #{target_script}: #{e.message}"
      Rails.logger.error e.backtrace.join("\n")
    end
  end

  def populate_item_script_fields(item, service)
    # Transliterate form (which is in Devanagari) to all configured script fields
    ITEM_SCRIPT_FIELDS.each do |field_name, target_script|
      next if item.send(field_name).present?

      begin
        transliterated = service.transliterate(item.form, from: "Devanagari", to: target_script)
        item.update_column(field_name, transliterated)
        Rails.logger.info "Populated #{field_name} for item #{item.id} (form: #{item.form}): #{transliterated}"
      rescue TransliterationService::TransliterationError => e
        Rails.logger.warn "Failed to transliterate item #{item.id} form to #{target_script}: #{e.message}"
      end
    end
  end

  def analyzer
    @analyzer ||= SanskritAnalyzer.new(raw_line, line: self)
  end

  def parse_critical_apparatus_markdown
    # Only parse if critical_apparatus changed and has content
    return unless critical_apparatus_changed? && critical_apparatus.present?

    begin
      parsed_data = CriticalApparatusParser.parse(critical_apparatus)

      # Only update the JSONB field if parsing succeeded and produced valid data
      if parsed_data.present? && parsed_data.is_a?(Hash)
        self.critical_apparatus_data = parsed_data
      end
    rescue StandardError => e
      # Add validation error if parsing fails
      errors.add(:critical_apparatus, "could not be parsed: #{e.message}")
    end
  end

  def validate_critical_apparatus_schema
    return if critical_apparatus_data.blank? || critical_apparatus_data == {}

    schema_errors = JSON::Validator.fully_validate(
      APPARATUS_SCHEMA,
      critical_apparatus_data
    )

    schema_errors.each do |error|
      errors.add(:critical_apparatus_data, error)
    end
  end
end
