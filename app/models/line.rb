require "rbai"

class Line < ApplicationRecord
  belongs_to :work, counter_cache: true
  has_many :originals, -> { order(:seq) }, dependent: :destroy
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
  end

  def chapter
    return nil if locus.blank?

    # Extract chapter from locus format like "AbhTs 5.2" -> "5"
    match = locus.match(/\s(\d+)\./)
    match ? match[1].to_i : nil
  end

  # Populate missing IAST and Sharada fields for this line
  def populate_missing_scripts!
    service = TransliterationService.new

    unless service.healthy?
      Rails.logger.warn "Transliteration service unavailable, skipping script population for line #{id}"
      return
    end

    populate_script_field(:iast, "IAST", service)
    populate_script_field(:sharada, "Sharada", service)
  end

  private

  def populate_script_field(field, target_script, service)
    return if send(field).present?

    begin
      transliterated = service.transliterate(raw_line, from: "Devanagari", to: target_script)
      update_column(field, transliterated)
      Rails.logger.info "Populated #{field} for line #{id}"
    rescue TransliterationService::TransliterationError => e
      Rails.logger.warn "Failed to transliterate line #{id} to #{target_script}: #{e.message}"
    end
  end

  def analyzer
    @analyzer ||= SanskritAnalyzer.new(raw_line)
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
