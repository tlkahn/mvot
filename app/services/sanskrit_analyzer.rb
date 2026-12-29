require "rbai"

# Service for analyzing Sanskrit text using LLM
# Can be used with any Sanskrit text, not just Line models
class SanskritAnalyzer
  attr_reader :text, :provider, :line

  def initialize(text, provider: :openai, line: nil)
    @text = text.to_s.strip
    @provider = provider
    @line = line
    raise ArgumentError, "text cannot be blank" if @text.blank?
  end

  # Analyze Sanskrit text and return raw JSON response
  # @param stream [Boolean] whether to use streaming
  # @param stub [Boolean] whether to use stubbed response (defaults to stub_by_default?)
  # @yield [String] chunks of response if streaming enabled
  # @return [String] full LLM response
  def analyze(stream: true, stub: nil, &block)
    stub = stub_by_default? if stub.nil?
    return stubbed_analysis if stub

    # Check API key is configured
    api_key = ENV["OPENAI_API_KEY"]
    if api_key.blank?
      Rails.logger.error "SanskritAnalyzer: OPENAI_API_KEY not configured"
      raise ArgumentError, "OPENAI_API_KEY not configured"
    end

    Rails.logger.info "SanskritAnalyzer analyzing text: #{@text} (provider: #{@provider}, stream: #{stream})"
    client = GenaiClient.new(provider: @provider, stream: stream)
    full_response = ""

    begin
      client.generate_content(decomposition_prompt) do |chunk|
        full_response += chunk
        print chunk
        $stdout.flush
        block&.call(chunk)
      end
      puts # Add newline after streaming completes
    rescue => e
      Rails.logger.error "SanskritAnalyzer API call failed: #{e.class} - #{e.message}\n#{e.backtrace.first(5).join("\n")}"
      raise
    end

    Rails.logger.info "SanskritAnalyzer response: #{full_response.length} chars total"
    full_response
  end

  # Translate Sanskrit text to specified language
  # @param lang [String, Symbol] target language (currently only 'en' supported)
  # @param stream [Boolean] whether to use streaming
  # @yield [String] chunks of response if streaming enabled
  # @return [String] translation
  def translate(lang: :en, stream: true, &block)
    client = GenaiClient.new(provider: @provider, stream: stream)
    full_response = ""

    client.generate_content(translation_prompt(lang)) do |chunk|
      full_response += chunk
      block&.call(chunk)
    end

    Rails.logger.info "SanskritAnalyzer translation response: #{full_response}"
    full_response.strip
  end

  # Parse LLM JSON response into structured data
  # @param json_str [String] raw JSON string from LLM
  # @return [Hash] parsed and validated structure
  # @raise [JSON::ParserError] if JSON is invalid
  # @raise [ArgumentError] if structure is invalid
  def parse_analysis(json_str)
    raise ArgumentError, "LLM response is empty" if json_str.blank?

    payload = JSON.parse(clean_llm_json(json_str))
    raise ArgumentError, "expected an array payload" unless payload.is_a?(Array)
    raise ArgumentError, "LLM response has no words" if payload.empty?

    validate_analysis_structure!(payload)
    payload
  end

  # Analyze and parse in one call
  # @param stub [Boolean] whether to use stubbed response (defaults to stub_by_default?)
  # @return [Hash] parsed analysis
  def analyze_and_parse(stream: true, stub: nil, &block)
    raw = analyze(stream: stream, stub: stub, &block)
    parse_analysis(raw)
  end

  private

  # Determine if stubbing should be enabled by default
  # In development, stub unless USE_REAL_GENAI=true is set
  # In other environments, never stub by default
  def stub_by_default?
    Rails.env.development? && ENV["USE_REAL_GENAI"] != "true"
  end

  def stubbed_analysis
    File.read(Rails.root.join("config", "stubs", "sanskrit_analysis.json"))
  end

  def decomposition_prompt
    prompt = "Decompose this Sanskrit line #{@text} into sandhi segments. " \
    "#{contextual_metadata}" \
    "Return a raw JSON object following the example below. Make sure all words " \
    "in the input are represented in the correct order, as originals and items. " \
    "Output only the JSON with no formatting, whitespace, or markdown code blocks. \n" \
    "```json\n" \
    "#{json_example.to_json}" \
    "\n```" \

    Rails.logger.info "=== SanskritAnalyzer Decomposition Prompt ==="
    Rails.logger.info "Text: #{@text}"
    Rails.logger.info "Context: #{contextual_metadata.present? ? contextual_metadata.strip : '(none)'}"
    Rails.logger.info "Full prompt length: #{prompt.length} chars"
    Rails.logger.info "First 100 chars: #{prompt[0...100]}"
    Rails.logger.debug "Full prompt: #{prompt}"

    prompt
  end

  def translation_prompt(lang)
    prompt = case lang.to_s
    when "en"
      "Translate this Sanskrit verse into English. " \
      "#{contextual_metadata}" \
      "Provide a clear, accurate translation " \
      "that captures the meaning and literary quality of the original. Return only the " \
      "translation text without any additional formatting or explanation.\n\nVerse: #{@text}"
    else
      raise ArgumentError, "Unsupported language: #{lang}"
    end

    Rails.logger.info "=== SanskritAnalyzer Translation Prompt ==="
    Rails.logger.info "Language: #{lang}"
    Rails.logger.info "Text: #{@text}"
    Rails.logger.info "#{contextual_metadata.present? ? contextual_metadata.strip : '(none)'}"
    Rails.logger.info "Full prompt length: #{prompt.length} chars"
    Rails.logger.debug "Full prompt: #{prompt}"

    prompt
  end

  # Clean LLM output by removing code fences and backticks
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
            "gram": "neuter",
            "gloss": "world; universe; all that exists"
          },
          {
            "form": "अर्णव",
            "lemma": "अर्णव",
            "pos": "noun",
            "gram": "masculine",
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
            "gram": "neuter, singular, accusative",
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
            "gram": "masculine",
            "gloss": "Tāraka (name of a demon); also means savior"
          },
          {
            "form": "अन्तकम्",
            "lemma": "अन्तक",
            "pos": "noun",
            "gram": "neuter, singular, accusative",
            "gloss": "destroyer; ender; killer"
          }
        ]
      }
    ]
  end

  def validate_analysis_structure!(payload)
    payload.each_with_index do |group, oi|
      raise ArgumentError, "payload[#{oi}] must be an object" unless group.is_a?(Hash)
      raise ArgumentError, "missing 'original' key at group #{oi}" unless group.key?("original")

      raw_items = group.fetch("items")
      raise ArgumentError, "items must be an array at group #{oi}" unless raw_items.is_a?(Array)

      # Normalize items — flatten nested arrays like [[{...}]] -> [{...}]
      items = raw_items.flatten.compact
      raise ArgumentError, "items must be a non-empty array at group #{oi}" if items.empty?

      items.each_with_index do |it, ii|
        unless it.is_a?(Hash)
          raise ArgumentError, "items[#{ii}] at group #{oi} must be an object, got #{it.class}: #{it.inspect}"
        end

        # Validate required fields
        required = %w[form lemma pos gram gloss]
        missing = required.reject { |k| it.key?(k) }
        raise KeyError, "Missing field(s) at group #{oi} item #{ii}: #{missing.join(', ')}" unless missing.empty?
      end
    end
  end

  # Build contextual metadata string for LLM prompts
  # Returns empty string if no line context available
  def contextual_metadata
    unless @line
      Rails.logger.debug "SanskritAnalyzer: No line context available"
      return ""
    end

    parts = []

    # Work-level context
    if @line.work
      parts << "Work: #{@line.work.name}"
      parts << "Category: #{@line.work.category}" if @line.work.category.present?
      parts << "Subsection: #{@line.work.subsection}" if @line.work.subsection.present?
    end

    # Line-level context
    parts << "Locus: #{@line.locus}" if @line.locus.present?
    parts << "Chapter: #{@line.chapter}" if @line.chapter
    parts << "Commentary: #{@line.commentary}" if @line.respond_to?(:commentary) && @line.commentary.present?

    if parts.empty?
      Rails.logger.debug "SanskritAnalyzer: Line context available but no metadata found"
      return ""
    end

    context_string = "\nContext: \n  #{parts.join(' | ')}. \n"
    Rails.logger.info "SanskritAnalyzer: Built context metadata with #{parts.length} parts: #{parts.join(', ')}"

    context_string
  end
end
