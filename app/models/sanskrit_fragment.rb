class SanskritFragment < ApplicationRecord
  validates :text, :text_hash, presence: true
  validates :text_hash, uniqueness: true

  before_validation :generate_text_hash, if: -> { text.present? && text_hash.blank? }

  # Supported scripts for detection and transliteration
  SUPPORTED_SCRIPTS = %w[Devanagari IAST Sharada].freeze

  # Find or create a cached fragment for the given text
  # Detects the input script and transliterates to all supported scripts
  def self.find_or_analyze(text)
    normalized_text = text.strip
    hash = generate_hash(normalized_text)

    # Try to find existing cached analysis
    fragment = find_by(text_hash: hash)
    return fragment if fragment

    service = TransliterationService.new
    detected_script = nil
    devanagari_text = normalized_text

    # Detect script and transliterate to Devanagari if needed
    if service.healthy?
      begin
        detected_script = service.detect_script(normalized_text)
        Rails.logger.info "Detected script for fragment: #{detected_script}"

        # If not Devanagari, transliterate to Devanagari for analysis
        if detected_script.present? && detected_script != "Devanagari"
          devanagari_text = service.transliterate(normalized_text, from: detected_script, to: "Devanagari")
          Rails.logger.info "Transliterated to Devanagari: #{devanagari_text}"
        end
      rescue TransliterationService::TransliterationError => e
        Rails.logger.warn "Script detection/transliteration failed: #{e.message}"
      end
    end

    # Analyze using Devanagari text
    analyzer = SanskritAnalyzer.new(devanagari_text)
    raw_analysis = analyzer.analyze
    payload = analyzer.parse_analysis(raw_analysis)

    # Create the fragment
    fragment = create!(
      text: normalized_text,
      text_hash: hash,
      analysis_data: payload,
      detected_script: detected_script,
      devanagari: devanagari_text
    )

    # Populate other script fields (non-blocking)
    begin
      fragment.populate_script_fields!
    rescue StandardError => e
      Rails.logger.warn "Failed to populate script fields: #{e.message}"
    end

    fragment
  rescue StandardError => e
    Rails.logger.error "Failed to analyze fragment: #{e.message}"
    Rails.logger.error e.backtrace.join("\n")
    nil
  end

  # The words of the analysis, as the words of a verse, but they are not saved
  def word_groups
    analysis_data.to_a.map do |group|
      group.fetch("items", []).flatten.compact.map { |item| Item.new(item.slice("form", "lemma", "pos", "gram", "gloss", "iast", "sharada")) }
    end
  end

  # Populate missing script fields by transliterating from Devanagari
  def populate_script_fields!
    return if devanagari.blank?

    service = TransliterationService.new
    return unless service.healthy?

    # Populate IAST if missing
    if iast.blank?
      begin
        self.iast = service.transliterate(devanagari, from: "Devanagari", to: "IAST")
      rescue TransliterationService::TransliterationError => e
        Rails.logger.warn "Failed to transliterate to IAST: #{e.message}"
      end
    end

    # Populate Sharada if missing
    if sharada.blank?
      begin
        self.sharada = service.transliterate(devanagari, from: "Devanagari", to: "Sharada")
      rescue TransliterationService::TransliterationError => e
        Rails.logger.warn "Failed to transliterate to Sharada: #{e.message}"
      end
    end

    # Populate script fields for each item in analysis_data
    populate_item_script_fields!(service)

    if changed?
      unless save
        Rails.logger.warn "Failed to save script fields: #{errors.full_messages.join(', ')}"
      end
    end
  end

  # Populate IAST and Sharada for each item in analysis_data
  def populate_item_script_fields!(service)
    return if analysis_data.blank?

    updated = false
    analysis_data.each do |group|
      items = group["items"]
      next if items.blank?

      items.flatten.compact.each do |item|
        form = item["form"]
        next if form.blank?

        # Populate IAST for item if missing
        if item["iast"].blank?
          begin
            item["iast"] = service.transliterate(form, from: "Devanagari", to: "IAST")
            updated = true
          rescue TransliterationService::TransliterationError => e
            Rails.logger.warn "Failed to transliterate item form to IAST: #{e.message}"
          end
        end

        # Populate Sharada for item if missing
        if item["sharada"].blank?
          begin
            item["sharada"] = service.transliterate(form, from: "Devanagari", to: "Sharada")
            updated = true
          rescue TransliterationService::TransliterationError => e
            Rails.logger.warn "Failed to transliterate item form to Sharada: #{e.message}"
          end
        end
      end
    end

    # Mark analysis_data as changed if we updated any items
    self.analysis_data_will_change! if updated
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
