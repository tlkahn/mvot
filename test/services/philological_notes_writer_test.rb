require "test_helper"

class PhilologicalNotesWriterTest < ActiveSupport::TestCase
  # Disable fixtures for this test since it's a pure service test
  self.use_instantiated_fixtures = false
  self.fixture_table_names = []

  def setup
    @readings = [
      { lemma: "विद्या", reading: "विद्याया", manuscript: "N1" },
      { lemma: "विद्या", reading: "विद्यायां", manuscript: "K" }
    ]
    @context = "VSpk 1.1 - Verse about knowledge"
    @writer = PhilologicalNotesWriter.new(@readings, context: @context)
  end

  test "initializes with readings array" do
    assert_equal @readings, @writer.readings
    assert_equal @context, @writer.context
    assert_equal :openai, @writer.provider
  end

  test "raises error for empty readings" do
    assert_raises(ArgumentError, "readings cannot be empty") do
      PhilologicalNotesWriter.new([])
    end
  end

  test "raises error for nil readings" do
    assert_raises(ArgumentError, "readings cannot be empty") do
      PhilologicalNotesWriter.new(nil)
    end
  end

  test "accepts custom provider" do
    writer = PhilologicalNotesWriter.new(@readings, provider: :anthropic)
    assert_equal :anthropic, writer.provider
  end

  test "accepts line context" do
    line = mock_line
    writer = PhilologicalNotesWriter.new(@readings, line: line)
    assert_equal line, writer.line
  end

  test "prompt includes Sanderson instruction" do
    prompt = @writer.send(:build_prompt)
    assert_includes prompt, "Prof Alexis G. J. S. Sanderson"
    assert_includes prompt, "philological/critical notes"
    assert_includes prompt, "Pāṇini"
  end

  test "prompt includes readings data" do
    prompt = @writer.send(:build_prompt)
    assert_includes prompt, "विद्याया"
    assert_includes prompt, "विद्यायां"
    assert_includes prompt, "N1"
    assert_includes prompt, "K"
  end

  test "prompt includes context when provided" do
    prompt = @writer.send(:build_prompt)
    assert_includes prompt, @context
  end

  test "prompt works without context" do
    writer = PhilologicalNotesWriter.new(@readings)
    prompt = writer.send(:build_prompt)
    assert_includes prompt, "विद्याया"
    # Should not have explicit context section
    refute_includes prompt, "Context:"
  end

  test "formats readings for prompt correctly" do
    formatted = @writer.send(:format_readings_for_prompt)
    assert_includes formatted, "Lemma: विद्या"
    assert_includes formatted, "Reading: विद्याया (N1)"
    assert_includes formatted, "Reading: विद्यायां (K)"
  end

  test "handles readings with multiple witnesses" do
    readings = [
      { lemma: "विद्या", reading: "विद्याया", manuscript: "N1, N2, K" }
    ]
    writer = PhilologicalNotesWriter.new(readings)
    formatted = writer.send(:format_readings_for_prompt)
    assert_includes formatted, "N1, N2, K"
  end

  test "handles ReadingVariant objects" do
    # Simulate ReadingVariant-like objects with sigla method
    variant1 = OpenStruct.new(
      lemma_text: "विद्या",
      reading_text: "विद्याया",
      sigla: [ "N1", "N2" ]
    )
    variant2 = OpenStruct.new(
      lemma_text: "विद्या",
      reading_text: "विद्यायां",
      sigla: [ "K" ]
    )

    writer = PhilologicalNotesWriter.new([ variant1, variant2 ])
    formatted = writer.send(:format_readings_for_prompt)
    assert_includes formatted, "Lemma: विद्या"
    assert_includes formatted, "विद्याया"
  end

  test "write returns stubbed response in development without USE_REAL_GENAI" do
    # Force stub mode
    writer = PhilologicalNotesWriter.new(@readings)
    response = writer.write(stub: true)

    assert response.is_a?(String)
    assert response.present?
  end

  test "write raises error when OPENAI_API_KEY not configured" do
    # Clear any existing API key
    original_key = ENV["OPENAI_API_KEY"]
    ENV["OPENAI_API_KEY"] = nil

    writer = PhilologicalNotesWriter.new(@readings)

    assert_raises(ArgumentError, "OPENAI_API_KEY not configured") do
      writer.write(stub: false)
    end
  ensure
    ENV["OPENAI_API_KEY"] = original_key
  end

  test "contextual_metadata includes line information when available" do
    line = mock_line
    writer = PhilologicalNotesWriter.new(@readings, line: line)

    metadata = writer.send(:contextual_metadata)
    assert_includes metadata, "VSpk"
    assert_includes metadata, "1.1"
  end

  test "contextual_metadata returns empty string without line" do
    writer = PhilologicalNotesWriter.new(@readings)
    metadata = writer.send(:contextual_metadata)
    assert_equal "", metadata
  end

  private

  def mock_line
    line = OpenStruct.new(
      locus: "VSpk 1.1",
      raw_line: "विद्याविनयसम्पन्ने",
      iast: "vidyāvinayasampanne",
      work: OpenStruct.new(
        name: "Vijñānabhairava",
        category: "Tantra",
        subsection: nil
      )
    )
    line.define_singleton_method(:respond_to?) { |method| [ :commentary, :work, :locus, :chapter ].include?(method) || super(method) }
    line.define_singleton_method(:chapter) { 1 }
    line.define_singleton_method(:commentary) { nil }
    line
  end
end
