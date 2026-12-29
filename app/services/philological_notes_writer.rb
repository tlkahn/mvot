require "rbai"

# Service for generating philological/critical notes comparing variant readings
# Uses GenAI to produce scholarly analysis in the style of Prof. Sanderson
class PhilologicalNotesWriter
  attr_reader :readings, :context, :provider, :line

  def initialize(readings, context: nil, provider: :openai, line: nil)
    @readings = readings.to_a
    @context = context
    @provider = provider
    @line = line
    raise ArgumentError, "readings cannot be empty" if @readings.empty?
  end

  # Generate philological notes comparing the variant readings
  # @param stream [Boolean] whether to use streaming
  # @param stub [Boolean] whether to use stubbed response (defaults to stub_by_default?)
  # @yield [String] chunks of response if streaming enabled
  # @return [String] full LLM response with philological notes
  def write(stream: true, stub: nil, &block)
    stub = stub_by_default? if stub.nil?
    return stubbed_response if stub

    # Check API key is configured
    api_key = ENV["OPENAI_API_KEY"]
    if api_key.blank?
      Rails.logger.error "PhilologicalNotesWriter: OPENAI_API_KEY not configured"
      raise ArgumentError, "OPENAI_API_KEY not configured"
    end

    Rails.logger.info "PhilologicalNotesWriter generating notes (provider: #{@provider}, stream: #{stream})"
    client = GenaiClient.new(provider: @provider, stream: stream)
    full_response = ""

    begin
      client.generate_content(build_prompt) do |chunk|
        full_response += chunk
        print chunk
        $stdout.flush
        block&.call(chunk)
      end
      puts # Add newline after streaming completes
    rescue => e
      Rails.logger.error "PhilologicalNotesWriter API call failed: #{e.class} - #{e.message}\n#{e.backtrace.first(5).join("\n")}"
      raise
    end

    Rails.logger.info "PhilologicalNotesWriter response: #{full_response.length} chars total"
    raise "The AI returned no text" if full_response.blank?

    full_response
  end

  private

  # Determine if stubbing should be enabled by default
  # In development, stub unless USE_REAL_GENAI=true is set
  # In other environments, never stub by default
  def stub_by_default?
    Rails.env.development? && ENV["USE_REAL_GENAI"] != "true"
  end

  def stubbed_response
    <<~NOTES
      ## Philological Notes

      The manuscript evidence presents two readings for the lemma in question:

      1. **Reading A**: Attested in manuscript(s) with straightforward morphology
      2. **Reading B**: An alternative reading that may represent a scribal variation

      ### Grammatical Analysis

      According to Pāṇinian analysis, both readings are grammatically possible. The first reading follows the standard sandhi rules (Pāṇini 6.1.87), while the second may reflect a regional or temporal variation in scribal practice.

      ### Editorial Recommendation

      Based on the manuscript distribution and grammatical considerations, the editor should consider the stemmatic weight of each witness before adopting a reading. Neither reading can be definitively rejected on grammatical grounds alone.

      ---
      *Note: This is a stubbed response for development purposes.*
    NOTES
  end

  def build_prompt
    prompt_parts = [
      "Please write Alexis Sanderson style philological/critical notes to compare and decide the choice of readings (or raise a new conjecture reading, if neither readings is preferrable). When applicable, use Pāṇini's grammar framework and terminology to find and support your viewpoints.",
      "",
      "## Variant Readings to Analyze:",
      "",
      format_readings_for_prompt
    ]

    if @context.present?
      prompt_parts.insert(2, "Context: #{@context}")
      prompt_parts.insert(3, "")
    end

    metadata = contextual_metadata
    if metadata.present?
      prompt_parts.insert(2, metadata)
    end

    prompt = prompt_parts.join("\n")

    Rails.logger.info "=== PhilologicalNotesWriter Prompt ==="
    Rails.logger.info "Readings count: #{@readings.length}"
    Rails.logger.info "Context: #{@context.present? ? @context : '(none)'}"
    Rails.logger.info "Full prompt length: #{prompt.length} chars"
    Rails.logger.debug "Full prompt: #{prompt}"

    prompt
  end

  def format_readings_for_prompt
    # Group readings by lemma
    grouped = group_readings_by_lemma

    grouped.map do |lemma, variants|
      lines = [ "Lemma: #{lemma}" ]
      variants.each do |variant|
        lines << "  - Reading: #{variant[:reading]} (#{variant[:witnesses]})"
      end
      lines.join("\n")
    end.join("\n\n")
  end

  def group_readings_by_lemma
    grouped = {}

    @readings.each do |reading|
      # Handle both Hash-like readings and ReadingVariant objects
      if reading.respond_to?(:lemma_text)
        # ReadingVariant object
        lemma = reading.lemma_text
        text = reading.reading_text
        witnesses = reading.respond_to?(:sigla) ? reading.sigla.join(", ") : ""
      else
        # Hash-like reading
        lemma = reading[:lemma] || reading["lemma"]
        text = reading[:reading] || reading["reading"]
        witnesses = reading[:manuscript] || reading["manuscript"] || ""
      end

      grouped[lemma] ||= []
      grouped[lemma] << { reading: text, witnesses: witnesses }
    end

    grouped
  end

  # Build contextual metadata string for LLM prompts
  # Returns empty string if no line context available
  def contextual_metadata
    unless @line
      Rails.logger.debug "PhilologicalNotesWriter: No line context available"
      return ""
    end

    parts = []

    # Work-level context
    if @line.respond_to?(:work) && @line.work
      parts << "Work: #{@line.work.name}"
      parts << "Category: #{@line.work.category}" if @line.work.respond_to?(:category) && @line.work.category.present?
      parts << "Subsection: #{@line.work.subsection}" if @line.work.respond_to?(:subsection) && @line.work.subsection.present?
    end

    # Line-level context
    parts << "Locus: #{@line.locus}" if @line.respond_to?(:locus) && @line.locus.present?
    parts << "Chapter: #{@line.chapter}" if @line.respond_to?(:chapter) && @line.chapter
    parts << "IAST: #{@line.iast}" if @line.respond_to?(:iast) && @line.iast.present?
    parts << "Devanagari: #{@line.raw_line}" if @line.respond_to?(:raw_line) && @line.raw_line.present?

    if parts.empty?
      Rails.logger.debug "PhilologicalNotesWriter: Line context available but no metadata found"
      return ""
    end

    context_string = "\nLine Context:\n  #{parts.join("\n  ")}\n"
    Rails.logger.info "PhilologicalNotesWriter: Built context metadata with #{parts.length} parts"

    context_string
  end
end
