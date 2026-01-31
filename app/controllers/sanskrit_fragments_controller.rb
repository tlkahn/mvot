class SanskritFragmentsController < ApplicationController
  # Require verified user for browser requests only (GET or requests with CSRF token)
  # API requests use API key authentication instead
  before_action :require_verified_user!, if: :browser_request?

  # API key authentication for external clients (e.g., Emacs)
  # Skip CSRF only for API requests with valid API key
  skip_before_action :verify_authenticity_token, only: [ :analyze, :analyze_text ], if: :valid_api_key?
  before_action :authenticate_api_request!, only: [ :analyze, :analyze_text ], unless: :browser_request?

  # Delimiters used to split Sanskrit text into individual verses/sentences
  # Includes both Unicode and ASCII representations
  VERSE_DELIMITERS = [
    "॥",      # Double danda (Devanagari)
    "।",      # Single danda (Devanagari)
    "//",     # Double slash (ASCII double danda)
    "/",      # Single slash (ASCII single danda)
    "||",     # Double pipe (ASCII double danda alternative)
    "|",      # Single pipe (ASCII single danda alternative)
    "।।",     # Two single dandas (sometimes used as double danda)
    ".",      # Period
    ";",      # Semicolon
    "\n",     # Newline
    "<br>", "<br/>" # Html newline
  ].freeze

  # GET /sanskrit_fragments?ids[]=1&ids[]=2
  # List fragments by IDs (reuses analyze view)
  def index
    @fragments = if params[:ids].present?
      SanskritFragment.where(id: params[:ids])
    else
      SanskritFragment.order(created_at: :desc).page(params[:page]).per(20)
    end

    respond_to do |format|
      format.html { render :analyze }
      format.json { render json: @fragments.map { |f| fragment_as_json(f) } }
    end
  end

  # GET /sanskrit_fragments/:id
  # Show a single fragment by ID (reuses analyze view)
  def show
    @fragment = SanskritFragment.find(params[:id])
    @fragments = [ @fragment ]

    respond_to do |format|
      format.html { render :analyze }
      format.json { render json: fragment_as_json(@fragment) }
    end
  end

  # GET /sanskrit_fragments/analyze
  # Analyzes paragraphs of Sanskrit text and renders them as line cards
  # Params:
  #   paragraphs: Array of Sanskrit text strings or a single string
  #               Text is split by verse delimiters: ॥ । // / || | . ; and newlines
  def analyze
    @paragraphs = normalize_paragraphs(params[:paragraphs])

    if @paragraphs.blank?
      respond_to do |format|
        format.html { render plain: "No paragraphs provided", status: :bad_request }
        format.json { render json: { error: "No paragraphs provided" }, status: :bad_request }
      end
      return
    end

    # Find or analyze each paragraph
    @fragments = @paragraphs.filter_map do |text|
      SanskritFragment.find_or_analyze(text)
    end

    respond_to do |format|
      format.html
      format.json { render json: @fragments.map { |f| fragment_as_json(f) } }
    end
  end

  # POST /sanskrit_fragments/analyze_text
  # Analyze a single text and return the fragment card partial
  # Used for AJAX requests
  def analyze_text
    text = params[:text]

    if text.blank?
      respond_to do |format|
        format.html { render plain: "No text provided", status: :bad_request }
        format.json { render json: { error: "No text provided" }, status: :bad_request }
      end
      return
    end

    @fragment = SanskritFragment.find_or_analyze(text)

    if @fragment.nil? || @fragment.analysis_data.blank?
      respond_to do |format|
        format.html { render plain: "Analysis failed", status: :unprocessable_entity }
        format.json { render json: { error: "Analysis failed" }, status: :unprocessable_entity }
      end
      return
    end

    respond_to do |format|
      format.html { render partial: "sanskrit_fragments/fragment_card", locals: { fragment: @fragment } }
      format.turbo_stream
      format.json { render json: fragment_as_json(@fragment) }
    end
  end

  private

  def normalize_paragraphs(input)
    return [] if input.blank?

    texts = input.is_a?(Array) ? input : [ input.to_s ]

    texts.flat_map { |text| extract_text_segments(text) }
         .flat_map { |text| split_by_verse_delimiters(text) }
         .map { |text| strip_markdown_formatting(text) }
         .reject(&:blank?)
  end

  def extract_text_segments(text)
    return [ text ] if text.blank?

    # Check if text contains HTML/XML tags
    return [ text ] unless text.match?(/<[^>]+>/)

    doc = Nokogiri::HTML.fragment(text)
    segments = []

    doc.children.each do |node|
      content = node.text.strip
      segments << content if content.present?
    end

    segments.presence || [ text ]
  end

  # Characters that should be stripped from the start/end of text
  QUOTE_CHARS = [
    '"',   # Straight double quote (U+0022)
    "\u201C", # Left double quotation mark
    "\u201D"  # Right double quotation mark
  ].freeze

  # Regex pattern to match common markdown leading markers:
  # - Block quotes: > or >>
  # - Headings: # or ## or ### etc.
  # - Unordered lists: -, +, *
  # - Ordered lists: 1., 2., 10., 1), 2) etc.
  MARKDOWN_LEADER_PATTERN = /^(?:>+|#+|[-+*]|\d+[.)]?\s*)\s*/

  def strip_markdown_formatting(text)
    quote_pattern = /\A[#{Regexp.escape(QUOTE_CHARS.join)}]|[#{Regexp.escape(QUOTE_CHARS.join)}]\z/

    result = text
      .strip
      .gsub(MARKDOWN_LEADER_PATTERN, "") # Remove markdown leading markers
      .gsub(quote_pattern, "") # Remove smart/straight quotes at start/end
      .strip

    # Return empty string for pure reference markers while preserving Sanskrit texts
    result.match?(/\A[^\p{L}]+\z/) ? "" : result
  end

  def split_by_verse_delimiters(text)
    # Build regex pattern from delimiters, escaping special regex characters
    # Sort by length descending to match longer delimiters first (e.g., "//" before "/")
    pattern = VERSE_DELIMITERS
      .sort_by { |d| -d.length }
      .map { |d| Regexp.escape(d) }
      .join("|")

    text.split(/#{pattern}/)
  end

  def fragment_as_json(fragment)
    {
      id: fragment.id,
      text: fragment.text,
      text_hash: fragment.text_hash,
      analysis: fragment.analysis_data
    }
  end

  # API Key Authentication
  # Accepts API key via X-API-Key header or Authorization: Bearer header
  # Set SANSKRIT_API_KEY environment variable to enable

  def extract_api_key
    # Check X-API-Key header first
    key = request.headers["X-API-Key"]
    return key if key.present?

    # Check Authorization: Bearer header
    auth_header = request.headers["Authorization"]
    if auth_header.present? && auth_header.start_with?("Bearer ")
      return auth_header.delete_prefix("Bearer ").strip
    end

    nil
  end

  def valid_api_key?
    configured_key = ENV["SANSKRIT_API_KEY"]
    return false if configured_key.blank?

    provided_key = extract_api_key
    return false if provided_key.blank?

    ActiveSupport::SecurityUtils.secure_compare(configured_key, provided_key)
  end

  def browser_request?
    # Consider it a browser request if it has a CSRF token or is a GET request
    request.get? || request.headers["X-CSRF-Token"].present?
  end

  def authenticate_api_request!
    Rails.logger.info "[API Auth] configured_key present: #{ENV['SANSKRIT_API_KEY'].present?}"
    Rails.logger.info "[API Auth] provided_key present: #{extract_api_key.present?}"
    Rails.logger.info "[API Auth] X-API-Key header: #{request.headers['X-API-Key'].inspect}"
    Rails.logger.info "[API Auth] Authorization header: #{request.headers['Authorization'].inspect}"
    Rails.logger.info "[API Auth] valid_api_key?: #{valid_api_key?}"
    return if valid_api_key?

    respond_to do |format|
      format.html { head :unauthorized }
      format.json { render json: { error: "Invalid or missing API key" }, status: :unauthorized }
    end
  end
end
