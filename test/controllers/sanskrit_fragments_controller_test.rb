require "test_helper"

class SanskritFragmentsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @fragment = sanskrit_fragments(:one)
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

  test "should return JSON when analyzing via GET" do
    get analyze_sanskrit_fragments_path(format: :json), params: {
      paragraphs: [ @fragment.text ]
    }
    assert_response :success
    json = JSON.parse(response.body)
    assert_kind_of Array, json
    assert json.first["text"].present?
  end

  # POST /sanskrit_fragments/analyze tests

  test "should return bad request when no paragraphs provided via POST" do
    post analyze_sanskrit_fragments_path
    assert_response :bad_request
  end

  test "should analyze paragraphs via POST with array param" do
    post analyze_sanskrit_fragments_path, params: {
      paragraphs: [ @fragment.text ]
    }
    assert_response :success
    assert_select ".line-card", minimum: 1
  end

  test "should analyze newline-separated paragraphs via POST" do
    fragment_two = sanskrit_fragments(:two)
    post analyze_sanskrit_fragments_path, params: {
      paragraphs: "#{@fragment.text}\n#{fragment_two.text}"
    }
    assert_response :success
    assert_select ".line-card", minimum: 2
  end

  # Verse delimiter splitting tests

  test "should split text by single danda" do
    fragment_two = sanskrit_fragments(:two)
    post analyze_sanskrit_fragments_path, params: {
      paragraphs: "#{@fragment.text}।#{fragment_two.text}"
    }
    assert_response :success
    assert_select ".line-card", minimum: 2
  end

  test "should split text by double danda" do
    fragment_two = sanskrit_fragments(:two)
    post analyze_sanskrit_fragments_path, params: {
      paragraphs: "#{@fragment.text}॥#{fragment_two.text}"
    }
    assert_response :success
    assert_select ".line-card", minimum: 2
  end

  test "should split text by ASCII slash" do
    fragment_two = sanskrit_fragments(:two)
    post analyze_sanskrit_fragments_path, params: {
      paragraphs: "#{@fragment.text}/#{fragment_two.text}"
    }
    assert_response :success
    assert_select ".line-card", minimum: 2
  end

  test "should split text by ASCII double slash" do
    fragment_two = sanskrit_fragments(:two)
    post analyze_sanskrit_fragments_path, params: {
      paragraphs: "#{@fragment.text}//#{fragment_two.text}"
    }
    assert_response :success
    assert_select ".line-card", minimum: 2
  end

  test "should split text by ASCII pipe" do
    fragment_two = sanskrit_fragments(:two)
    post analyze_sanskrit_fragments_path, params: {
      paragraphs: "#{@fragment.text}|#{fragment_two.text}"
    }
    assert_response :success
    assert_select ".line-card", minimum: 2
  end

  test "should split text by ASCII double pipe" do
    fragment_two = sanskrit_fragments(:two)
    post analyze_sanskrit_fragments_path, params: {
      paragraphs: "#{@fragment.text}||#{fragment_two.text}"
    }
    assert_response :success
    assert_select ".line-card", minimum: 2
  end

  test "should split text by period" do
    fragment_two = sanskrit_fragments(:two)
    post analyze_sanskrit_fragments_path, params: {
      paragraphs: "#{@fragment.text}.#{fragment_two.text}"
    }
    assert_response :success
    assert_select ".line-card", minimum: 2
  end

  test "should split text by semicolon" do
    fragment_two = sanskrit_fragments(:two)
    post analyze_sanskrit_fragments_path, params: {
      paragraphs: "#{@fragment.text};#{fragment_two.text}"
    }
    assert_response :success
    assert_select ".line-card", minimum: 2
  end

  test "should split text by mixed delimiters" do
    fragment_two = sanskrit_fragments(:two)
    post analyze_sanskrit_fragments_path, params: {
      paragraphs: "#{@fragment.text}।#{fragment_two.text}॥#{@fragment.text}"
    }
    assert_response :success
    assert_select ".line-card", minimum: 3
  end

  test "should handle consecutive delimiters without creating empty segments" do
    post analyze_sanskrit_fragments_path, params: {
      paragraphs: "#{@fragment.text}।।"
    }
    assert_response :success
    assert_select ".line-card", 1
  end

  test "should handle text with only delimiters" do
    post analyze_sanskrit_fragments_path, params: {
      paragraphs: "।॥//"
    }
    assert_response :bad_request
  end

  test "should split array elements by delimiters" do
    fragment_two = sanskrit_fragments(:two)
    post analyze_sanskrit_fragments_path, params: {
      paragraphs: [ "#{@fragment.text}।#{fragment_two.text}" ]
    }
    assert_response :success
    assert_select ".line-card", minimum: 2
  end

  test "should return JSON with split verses" do
    fragment_two = sanskrit_fragments(:two)
    post analyze_sanskrit_fragments_path(format: :json), params: {
      paragraphs: "#{@fragment.text}।#{fragment_two.text}"
    }
    assert_response :success
    json = JSON.parse(response.body)
    assert_kind_of Array, json
    assert json.length >= 2
  end

  test "should return JSON when analyzing via POST" do
    post analyze_sanskrit_fragments_path(format: :json), params: {
      paragraphs: [ @fragment.text ]
    }
    assert_response :success
    json = JSON.parse(response.body)
    assert_kind_of Array, json
    assert_equal @fragment.text, json.first["text"]
  end

  test "should analyze JSON payload via POST" do
    post analyze_sanskrit_fragments_path(format: :json),
      params: { paragraphs: [ @fragment.text ] }.to_json,
      headers: { "Content-Type" => "application/json" }
    assert_response :success
    json = JSON.parse(response.body)
    assert_kind_of Array, json
  end

  # POST /sanskrit_fragments/analyze_text tests

  test "should return bad request when no text provided for analyze_text" do
    post analyze_text_sanskrit_fragments_path
    assert_response :bad_request
  end

  test "should analyze single text and return HTML partial" do
    post analyze_text_sanskrit_fragments_path, params: { text: @fragment.text }
    assert_response :success
    assert_select ".line-card", 1
  end

  test "should analyze single text and return JSON" do
    post analyze_text_sanskrit_fragments_path(format: :json), params: {
      text: @fragment.text
    }
    assert_response :success
    json = JSON.parse(response.body)
    assert_equal @fragment.text, json["text"]
    assert json["analysis"].present?
  end

  test "should return turbo_stream response when requested" do
    post analyze_text_sanskrit_fragments_path,
      params: { text: @fragment.text },
      headers: { "Accept" => "text/vnd.turbo-stream.html" }
    assert_response :success
    assert_match /turbo-stream/, response.content_type
  end

  # Fragment card rendering tests

  test "fragment card should display original text" do
    post analyze_text_sanskrit_fragments_path, params: { text: @fragment.text }
    assert_response :success
    assert_select ".orig-text p", text: @fragment.text
  end

  test "fragment card should display decomposed tokens when analysis exists" do
    post analyze_text_sanskrit_fragments_path, params: { text: @fragment.text }
    assert_response :success
    assert_select ".decomp-text .token", minimum: 1
  end

  test "fragment card should display word-by-word analysis" do
    post analyze_text_sanskrit_fragments_path, params: { text: @fragment.text }
    assert_response :success
    assert_select ".word-by-word-container .word-entry", minimum: 1
  end

  # Caching behavior tests

  test "should use cached fragment when text already analyzed" do
    # First request creates or finds a fragment
    post analyze_text_sanskrit_fragments_path, params: { text: @fragment.text }
    assert_response :success

    # Second request should use cached result
    assert_no_difference "SanskritFragment.count" do
      post analyze_text_sanskrit_fragments_path, params: { text: @fragment.text }
    end
    assert_response :success
  end
end
