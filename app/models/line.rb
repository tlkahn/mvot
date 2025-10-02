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

  def analyze
    g = GenaiClient.new(provider: :openai, stream: true)
    full_response = ""
    g.generate_content(llm_instruction(self.raw_line, feat: "decomp")) do |chunk|
      full_response += chunk
    end
    Rails.logger.info "rbai full_response: #{full_response}"
    full_response
  end

  def translate!(lang: "en")
    g = GenaiClient.new(provider: :openai, stream: true)
    full_response = ""
    g.generate_content(llm_instruction(self.raw_line, feat: "trans_#{lang}")) do |chunk|
      full_response += chunk
    end
    Rails.logger.info "rbai translation response: #{full_response}"

    translation = full_response.strip
    update!(translation_en: translation) if lang == "en"
    translation
  end

  def llm_instruction(verse, feat: "decomp")
    case feat
    when "decomp"
      prompt = ""
      prompt << "Decompose this Sanskrit line #{verse} into sandhi segments. " \
                "Return a raw JSON object following the example below. Make sure all words " \
                "in the input are represented in the correct order, as originals and items. " \
                "Output only the JSON with no formatting, whitespace, or markdown code blocks. " \
                "#{json_example}"
      prompt
    when "trans_en"
      "Translate this Sanskrit verse into English. Provide a clear, accurate translation " \
      "that captures the meaning and literary quality of the original. Return only the " \
      "translation text without any additional formatting or explanation.\n\nVerse: #{verse}"
    else
      raise ArgumentError, "Unknown feature: #{feat}"
    end
  end

  def ingest_analysis!(json_str)
    Rails.logger.level = 0  # Enable debug level logging
    payload = JSON.parse(clean_llm_json(json_str))
    raise ArgumentError, "expected an array payload" unless payload.is_a?(Array)

    ActiveRecord::Base.transaction do
      lock!
      originals.destroy_all

      payload.each_with_index do |group, oi|
        raise ArgumentError, "payload[#{oi}] must be an object" unless group.is_a?(Hash)

        original_text = String(group.fetch("original")).strip

        raw_items = group.fetch("items")
        raise ArgumentError, "items must be an array at group #{oi}" unless raw_items.is_a?(Array)

        # NEW: normalize items — flatten nested arrays like [[{...}]] -> [{...}]
        items = raw_items.flatten.compact
        raise ArgumentError, "items must be a non-empty array at group #{oi}" if items.empty?

        o = originals.create!(original: original_text, seq: oi + 1)

        items.each_with_index do |it, ii|
          unless it.is_a?(Hash)
            raise ArgumentError, "items[#{ii}] at group #{oi} must be an object, got #{it.class}: #{it.inspect}"
          end

          # Optional: strict key check for clearer errors
          required = %w[form lemma pos gram gloss]
          missing  = required.reject { |k| it.key?(k) }
          raise KeyError, "Missing field(s) at group #{oi} item #{ii}: #{missing.join(', ')}" unless missing.empty?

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

  private

  # Be tolerant of accidental code fences from LLMs.
  def clean_llm_json(s)
    s = s.to_s.strip
    s = s.gsub(/\A```(?:json)?\s*|\s*```\z/, "")
    s = s.gsub(/\A`+|`+\z/, "")
    s
  end

  def json_example
    [
      {
        "original": "जगदर्णवमग्नानां",
        "items": [
          {
            "form": "जगत्",
            "lemma": "जगत्",
            "pos": "noun",
            "gram": "neuter noun",
            "gloss": "world; universe; all that exists"
          },
          {
            "form": "अर्णव",
            "lemma": "अर्णव",
            "pos": "noun",
            "gram": "masculine noun",
            "gloss": "ocean; sea; vast expanse of water"
          },
          {
            "form": "मग्नं",
            "lemma": "मग्न",
            "pos": "participle",
            "gram": "past passive participle of √maj",
            "gloss": "immersed; sunken; plunged"
          },
          {
            "form": "आनाम्",
            "lemma": "आनाम्",
            "pos": "suffix",
            "gram": "genitive plural ending",
            "gloss": "of (those who…)"
          }
        ]
      },
      {
        "original": "तारकं",
        "items": [
          {
            "form": "तारकं",
            "lemma": "तारक",
            "pos": "noun",
            "gram": "neuter noun; accusative singular",
            "gloss": "savior; deliverer; one who enables crossing over"
          }
        ]
      },
      {
        "original": "तारकान्तकम्",
        "items": [
          {
            "form": "तारक",
            "lemma": "तारक",
            "pos": "noun",
            "gram": "masculine noun",
            "gloss": "Tāraka (name of a demon); also means savior"
          },
          {
            "form": "अन्तकम्",
            "lemma": "अन्तक",
            "pos": "noun",
            "gram": "neuter noun; accusative singular",
            "gloss": "destroyer; ender; killer"
          }
        ]
      }
    ]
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
