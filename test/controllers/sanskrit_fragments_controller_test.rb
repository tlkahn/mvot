require "test_helper"

class SanskritFragmentsControllerTest < ActionDispatch::IntegrationTest
  # Stubbed LLM response for all analysis calls
  STUBBED_ANALYSIS_JSON = [
    {
      "original" => "धर्मो रक्षति रक्षितः",
      "items" => [
        { "form" => "धर्मः", "lemma" => "धर्म", "pos" => "noun", "gram" => "m.sg.nom", "gloss" => "righteousness" },
        { "form" => "रक्षति", "lemma" => "रक्ष्", "pos" => "verb", "gram" => "3.sg.pres", "gloss" => "protects" },
        { "form" => "रक्षितः", "lemma" => "रक्षित", "pos" => "ppp", "gram" => "m.sg.nom", "gloss" => "protected" }
      ]
    }
  ].to_json.freeze

  # Test API key for authentication
  TEST_API_KEY = "test-api-key-for-sanskrit-fragments".freeze

  setup do
    @fragment = sanskrit_fragments(:one)

    # Set API key for tests
    ENV["SANSKRIT_API_KEY"] = TEST_API_KEY

    # Stub SanskritAnalyzer#analyze to return canned response (avoid real LLM calls)
    SanskritAnalyzer.any_instance.stubs(:analyze).returns(STUBBED_ANALYSIS_JSON)

    # Stub TransliterationService to skip network calls
    TransliterationService.any_instance.stubs(:healthy?).returns(false)
  end

  teardown do
    ENV.delete("SANSKRIT_API_KEY")
  end

  # Helper to make authenticated POST requests
  def post_with_api_key(path, **options)
    options[:headers] ||= {}
    options[:headers]["X-API-Key"] = TEST_API_KEY
    post path, **options
  end

  # GET /sanskrit_fragments/analyze tests

  test "should return bad request when no paragraphs provided via GET" do
    get analyze_sanskrit_fragments_path
    assert_response :bad_request
  end

  test "should analyze paragraphs via GET with array param" do
    get analyze_sanskrit_fragments_path, params: {
      paragraphs: [ @fragment.text ]
    }
    assert_response :success
    assert_select ".line-card", minimum: 1
  end

  test "the words of a fragment are plain text" do
    get analyze_sanskrit_fragments_path, params: { paragraphs: [ @fragment.text ] }

    assert_select "span.token", text: "धर्मः"
    assert_select "span.word-entry-form"
    assert_select ".word-sidebar, a.token, a.word-entry-form", false
  end

  test "should return JSON when analyzing via GET" do
    get analyze_sanskrit_fragments_path(format: :json), params: {
      paragraphs: [ @fragment.text ]
    }
    assert_response :success
    json = JSON.parse(response.body)
    assert_kind_of Array, json
    assert json.first["text"].present?
  end

  # API Authentication tests

  test "should return unauthorized when POST without API key" do
    post analyze_sanskrit_fragments_path(format: :json), params: {
      paragraphs: [ @fragment.text ]
    }
    assert_response :unauthorized
    json = JSON.parse(response.body)
    assert_equal "Invalid or missing API key", json["error"]
  end

  test "should return unauthorized when POST with invalid API key" do
    post analyze_sanskrit_fragments_path(format: :json),
      params: { paragraphs: [ @fragment.text ] },
      headers: { "X-API-Key" => "invalid-key" }
    assert_response :unauthorized
  end

  test "should accept Authorization Bearer header" do
    post analyze_sanskrit_fragments_path(format: :json),
      params: { paragraphs: [ @fragment.text ] },
      headers: { "Authorization" => "Bearer #{TEST_API_KEY}" }
    assert_response :success
  end

  # POST /sanskrit_fragments/analyze tests

  test "should return bad request when no paragraphs provided via POST" do
    post_with_api_key analyze_sanskrit_fragments_path
    assert_response :bad_request
  end

  test "should analyze paragraphs via POST with array param" do
    post_with_api_key analyze_sanskrit_fragments_path, params: {
      paragraphs: [ @fragment.text ]
    }
    assert_response :success
    assert_select ".line-card", minimum: 1
  end

  test "should analyze newline-separated paragraphs via POST" do
    fragment_two = sanskrit_fragments(:two)
    post_with_api_key analyze_sanskrit_fragments_path, params: {
      paragraphs: "#{@fragment.text}\n#{fragment_two.text}"
    }
    assert_response :success
    assert_select ".line-card", minimum: 2
  end

  # Verse delimiter splitting tests

  test "should split text by single danda" do
    fragment_two = sanskrit_fragments(:two)
    post_with_api_key analyze_sanskrit_fragments_path, params: {
      paragraphs: "#{@fragment.text}।#{fragment_two.text}"
    }
    assert_response :success
    assert_select ".line-card", minimum: 2
  end

  test "should split text by double danda" do
    fragment_two = sanskrit_fragments(:two)
    post_with_api_key analyze_sanskrit_fragments_path, params: {
      paragraphs: "#{@fragment.text}॥#{fragment_two.text}"
    }
    assert_response :success
    assert_select ".line-card", minimum: 2
  end

  test "should split text by ASCII slash" do
    fragment_two = sanskrit_fragments(:two)
    post_with_api_key analyze_sanskrit_fragments_path, params: {
      paragraphs: "#{@fragment.text}/#{fragment_two.text}"
    }
    assert_response :success
    assert_select ".line-card", minimum: 2
  end

  test "should split text by ASCII double slash" do
    fragment_two = sanskrit_fragments(:two)
    post_with_api_key analyze_sanskrit_fragments_path, params: {
      paragraphs: "#{@fragment.text}//#{fragment_two.text}"
    }
    assert_response :success
    assert_select ".line-card", minimum: 2
  end

  test "should split text by ASCII pipe" do
    fragment_two = sanskrit_fragments(:two)
    post_with_api_key analyze_sanskrit_fragments_path, params: {
      paragraphs: "#{@fragment.text}|#{fragment_two.text}"
    }
    assert_response :success
    assert_select ".line-card", minimum: 2
  end

  test "should split text by ASCII double pipe" do
    fragment_two = sanskrit_fragments(:two)
    post_with_api_key analyze_sanskrit_fragments_path, params: {
      paragraphs: "#{@fragment.text}||#{fragment_two.text}"
    }
    assert_response :success
    assert_select ".line-card", minimum: 2
  end

  test "should split text by period" do
    fragment_two = sanskrit_fragments(:two)
    post_with_api_key analyze_sanskrit_fragments_path, params: {
      paragraphs: "#{@fragment.text}.#{fragment_two.text}"
    }
    assert_response :success
    assert_select ".line-card", minimum: 2
  end

  test "should split text by semicolon" do
    fragment_two = sanskrit_fragments(:two)
    post_with_api_key analyze_sanskrit_fragments_path, params: {
      paragraphs: "#{@fragment.text};#{fragment_two.text}"
    }
    assert_response :success
    assert_select ".line-card", minimum: 2
  end

  test "should split text by mixed delimiters" do
    fragment_two = sanskrit_fragments(:two)
    post_with_api_key analyze_sanskrit_fragments_path, params: {
      paragraphs: "#{@fragment.text}।#{fragment_two.text}॥#{@fragment.text}"
    }
    assert_response :success
    assert_select ".line-card", minimum: 3
  end

  test "should handle consecutive delimiters without creating empty segments" do
    post_with_api_key analyze_sanskrit_fragments_path, params: {
      paragraphs: "#{@fragment.text}।।"
    }
    assert_response :success
    assert_select ".line-card", 1
  end

  test "should handle text with only delimiters" do
    post_with_api_key analyze_sanskrit_fragments_path, params: {
      paragraphs: "।॥//"
    }
    assert_response :bad_request
  end

  test "should split array elements by delimiters" do
    fragment_two = sanskrit_fragments(:two)
    post_with_api_key analyze_sanskrit_fragments_path, params: {
      paragraphs: [ "#{@fragment.text}।#{fragment_two.text}" ]
    }
    assert_response :success
    assert_select ".line-card", minimum: 2
  end

  test "should return JSON with split verses" do
    fragment_two = sanskrit_fragments(:two)
    post_with_api_key analyze_sanskrit_fragments_path(format: :json), params: {
      paragraphs: "#{@fragment.text}।#{fragment_two.text}"
    }
    assert_response :success
    json = JSON.parse(response.body)
    assert_kind_of Array, json
    assert json.length >= 2
  end

  # Markdown formatting stripping tests

  test "should strip markdown quote markers from text" do
    post_with_api_key analyze_sanskrit_fragments_path(format: :json), params: {
      paragraphs: "> #{@fragment.text}"
    }
    assert_response :success
    json = JSON.parse(response.body)
    assert_equal @fragment.text, json.first["text"]
  end

  test "should strip markdown quote markers from multiple lines" do
    fragment_two = sanskrit_fragments(:two)
    post_with_api_key analyze_sanskrit_fragments_path(format: :json), params: {
      paragraphs: "> #{@fragment.text}\n> #{fragment_two.text}"
    }
    assert_response :success
    json = JSON.parse(response.body)
    assert json.length >= 2
    assert_equal @fragment.text, json.first["text"]
  end

  test "should strip smart quotes from text" do
    post_with_api_key analyze_sanskrit_fragments_path(format: :json), params: {
      paragraphs: "\u201C#{@fragment.text}\u201D"
    }
    assert_response :success
    json = JSON.parse(response.body)
    assert_equal @fragment.text, json.first["text"]
  end

  test "should strip straight quotes from text" do
    post_with_api_key analyze_sanskrit_fragments_path(format: :json), params: {
      paragraphs: "\"#{@fragment.text}\""
    }
    assert_response :success
    json = JSON.parse(response.body)
    assert_equal @fragment.text, json.first["text"]
  end

  test "should filter out verse numbers (digits only)" do
    post_with_api_key analyze_sanskrit_fragments_path(format: :json), params: {
      paragraphs: "#{@fragment.text}।42"
    }
    assert_response :success
    json = JSON.parse(response.body)
    assert_equal 1, json.length
    assert_equal @fragment.text, json.first["text"]
  end

  test "should filter out multiple verse numbers" do
    fragment_two = sanskrit_fragments(:two)
    post_with_api_key analyze_sanskrit_fragments_path(format: :json), params: {
      paragraphs: "1।#{@fragment.text}।2।#{fragment_two.text}।3"
    }
    assert_response :success
    json = JSON.parse(response.body)
    assert_equal 2, json.length
  end

  test "should handle text with only verse numbers" do
    post_with_api_key analyze_sanskrit_fragments_path, params: {
      paragraphs: "1।2।3"
    }
    assert_response :bad_request
  end

  test "should strip markdown heading markers" do
    post_with_api_key analyze_sanskrit_fragments_path(format: :json), params: {
      paragraphs: "## #{@fragment.text}"
    }
    assert_response :success
    json = JSON.parse(response.body)
    assert_equal @fragment.text, json.first["text"]
  end

  test "should strip markdown unordered list markers" do
    post_with_api_key analyze_sanskrit_fragments_path(format: :json), params: {
      paragraphs: "- #{@fragment.text}"
    }
    assert_response :success
    json = JSON.parse(response.body)
    assert_equal @fragment.text, json.first["text"]
  end

  test "should strip markdown ordered list markers" do
    post_with_api_key analyze_sanskrit_fragments_path(format: :json), params: {
      paragraphs: "1. #{@fragment.text}"
    }
    assert_response :success
    json = JSON.parse(response.body)
    assert_equal @fragment.text, json.first["text"]
  end

  test "should strip combined markdown formatting and quotes" do
    post_with_api_key analyze_sanskrit_fragments_path(format: :json), params: {
      paragraphs: "> \u201C#{@fragment.text}\u201D"
    }
    assert_response :success
    json = JSON.parse(response.body)
    assert_equal @fragment.text, json.first["text"]
  end

  test "should return JSON when analyzing via POST" do
    post_with_api_key analyze_sanskrit_fragments_path(format: :json), params: {
      paragraphs: [ @fragment.text ]
    }
    assert_response :success
    json = JSON.parse(response.body)
    assert_kind_of Array, json
    assert_equal @fragment.text, json.first["text"]
  end

  test "should analyze JSON payload via POST" do
    post_with_api_key analyze_sanskrit_fragments_path(format: :json),
      params: { paragraphs: [ @fragment.text ] }.to_json,
      headers: { "Content-Type" => "application/json" }
    assert_response :success
    json = JSON.parse(response.body)
    assert_kind_of Array, json
  end

  # POST /sanskrit_fragments/analyze_text tests

  test "should return bad request when no text provided for analyze_text" do
    post_with_api_key analyze_text_sanskrit_fragments_path
    assert_response :bad_request
  end

  test "should analyze single text and return HTML partial" do
    post_with_api_key analyze_text_sanskrit_fragments_path, params: { text: @fragment.text }
    assert_response :success
    assert_select ".line-card", 1
  end

  test "should analyze single text and return JSON" do
    post_with_api_key analyze_text_sanskrit_fragments_path(format: :json), params: {
      text: @fragment.text
    }
    assert_response :success
    json = JSON.parse(response.body)
    assert_equal @fragment.text, json["text"]
    assert json["analysis"].present?
  end

  test "should return turbo_stream response when requested" do
    post_with_api_key analyze_text_sanskrit_fragments_path,
      params: { text: @fragment.text },
      headers: { "Accept" => "text/vnd.turbo-stream.html" }
    assert_response :success
    assert_match /turbo-stream/, response.content_type
  end

  # Fragment card rendering tests

  test "fragment card should display original text" do
    post_with_api_key analyze_text_sanskrit_fragments_path, params: { text: @fragment.text }
    assert_response :success
    assert_select ".orig-text p", text: @fragment.text
  end

  test "the copy button of a fragment is an icon" do
    get analyze_sanskrit_fragments_path, params: { paragraphs: [ "धर्मो रक्षति रक्षितः" ] }

    assert_icon_buttons [ "Copy raw verse" ], ".line-controls"
  end

  test "fragment card should display decomposed tokens when analysis exists" do
    post_with_api_key analyze_text_sanskrit_fragments_path, params: { text: @fragment.text }
    assert_response :success
    assert_select ".decomp-text .token", minimum: 1
  end

  test "fragment card should display word-by-word analysis" do
    post_with_api_key analyze_text_sanskrit_fragments_path, params: { text: @fragment.text }
    assert_response :success
    assert_select ".word-by-word-container .word-entry", minimum: 1
  end

  test "each word of a fragment is a row with its form, lemma, grammar and meaning" do
    post_with_api_key analyze_text_sanskrit_fragments_path, params: { text: @fragment.text }

    assert_equal [ [ "धर्मः", "धर्म", "noun m.sg.nom", "righteousness" ], [ "रक्षति", "रक्ष्", "verb 3.sg.pres", "protects" ],
                   [ "रक्षितः", "रक्षित", "ppp m.sg.nom", "protected" ] ], rows_of_words
    assert_select ".word-entry-form[data-item-id]", 0
  end

  # Caching behavior tests

  test "should use cached fragment when text already analyzed" do
    # First request creates or finds a fragment
    post_with_api_key analyze_text_sanskrit_fragments_path, params: { text: @fragment.text }
    assert_response :success

    # Second request should use cached result
    assert_no_difference "SanskritFragment.count" do
      post_with_api_key analyze_text_sanskrit_fragments_path, params: { text: @fragment.text }
    end
    assert_response :success
  end
end
