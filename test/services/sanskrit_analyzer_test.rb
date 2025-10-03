require "test_helper"

class SanskritAnalyzerTest < ActiveSupport::TestCase
  # Disable fixtures for this test since it's a pure service test
  self.use_instantiated_fixtures = false
  self.fixture_table_names = []

  def setup
    @verse = "जगदर्णवमग्नानां तारकं तारकान्तकम्"
    @analyzer = SanskritAnalyzer.new(@verse)
  end

  test "initializes with text" do
    assert_equal @verse, @analyzer.text
    assert_equal :openai, @analyzer.provider
  end

  test "raises error for blank text" do
    assert_raises(ArgumentError, "text cannot be blank") do
      SanskritAnalyzer.new("")
    end
  end

  test "accepts custom provider" do
    analyzer = SanskritAnalyzer.new(@verse, provider: :anthropic)
    assert_equal :anthropic, analyzer.provider
  end

  test "parse_analysis parses valid JSON" do
    json_str = [
      {
        "original": "जगदर्णवमग्नानां",
        "items": [
          {
            "form": "जगत्",
            "lemma": "जगत्",
            "pos": "noun",
            "gram": "neuter noun",
            "gloss": "world"
          }
        ]
      }
    ].to_json

    result = @analyzer.parse_analysis(json_str)
    assert_instance_of Array, result
    assert_equal 1, result.length
    assert_equal "जगदर्णवमग्नानां", result[0]["original"]
  end

  test "parse_analysis handles code fences" do
    json_str = "```json\n[{\"original\": \"test\", \"items\": [{\"form\": \"a\", \"lemma\": \"b\", \"pos\": \"c\", \"gram\": \"d\", \"gloss\": \"e\"}]}]\n```"

    result = @analyzer.parse_analysis(json_str)
    assert_instance_of Array, result
  end

  test "parse_analysis raises error for invalid JSON" do
    assert_raises(JSON::ParserError) do
      @analyzer.parse_analysis("not json")
    end
  end

  test "parse_analysis raises error for non-array payload" do
    error = assert_raises(ArgumentError) do
      @analyzer.parse_analysis('{"key": "value"}')
    end
    assert_equal "expected an array payload", error.message
  end

  test "parse_analysis validates structure requires original key" do
    json_str = '[{"items": []}]'

    error = assert_raises(ArgumentError) do
      @analyzer.parse_analysis(json_str)
    end
    assert_match(/missing 'original' key/, error.message)
  end

  test "parse_analysis validates items is array" do
    json_str = '[{"original": "test", "items": "not_array"}]'

    error = assert_raises(ArgumentError) do
      @analyzer.parse_analysis(json_str)
    end
    assert_match(/items must be an array/, error.message)
  end

  test "parse_analysis validates items not empty" do
    json_str = '[{"original": "test", "items": []}]'

    error = assert_raises(ArgumentError) do
      @analyzer.parse_analysis(json_str)
    end
    assert_match(/items must be a non-empty array/, error.message)
  end

  test "parse_analysis flattens nested item arrays" do
    json_str = '[{"original": "test", "items": [[{"form": "a", "lemma": "b", "pos": "c", "gram": "d", "gloss": "e"}]]}]'

    result = @analyzer.parse_analysis(json_str)
    assert_equal 1, result[0]["items"].length
  end

  test "parse_analysis validates required item fields" do
    json_str = '[{"original": "test", "items": [{"form": "a"}]}]'

    error = assert_raises(KeyError) do
      @analyzer.parse_analysis(json_str)
    end
    assert_match(/Missing field/, error.message)
  end

  test "decomposition_prompt includes text and example" do
    prompt = @analyzer.send(:decomposition_prompt)
    assert_includes prompt, @verse
    assert_includes prompt, "Decompose this Sanskrit line"
    assert_includes prompt, "sandhi segments"
  end

  test "translation_prompt supports english" do
    prompt = @analyzer.send(:translation_prompt, :en)
    assert_includes prompt, @verse
    assert_includes prompt, "Translate this Sanskrit verse into English"
  end

  test "translation_prompt raises error for unsupported language" do
    error = assert_raises(ArgumentError) do
      @analyzer.send(:translation_prompt, :fr)
    end
    assert_equal "Unsupported language: fr", error.message
  end

  test "clean_llm_json removes json code fences" do
    input = "```json\n{\"key\": \"value\"}\n```"
    result = @analyzer.send(:clean_llm_json, input)
    assert_equal '{"key": "value"}', result
  end

  test "clean_llm_json removes code fences without language" do
    input = "```\n{\"key\": \"value\"}\n```"
    result = @analyzer.send(:clean_llm_json, input)
    assert_equal '{"key": "value"}', result
  end

  test "clean_llm_json removes backticks" do
    input = "`{\"key\": \"value\"}`"
    result = @analyzer.send(:clean_llm_json, input)
    assert_equal '{"key": "value"}', result
  end
end
