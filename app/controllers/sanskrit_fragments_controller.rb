class SanskritFragmentsController < ApplicationController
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
  #   paragraphs: Array of Sanskrit text strings or a single string (newline-separated)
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

    if input.is_a?(Array)
      input.map(&:strip).reject(&:blank?)
    else
      input.to_s.split(/\n+/).map(&:strip).reject(&:blank?)
    end
  end

  def fragment_as_json(fragment)
    {
      id: fragment.id,
      text: fragment.text,
      text_hash: fragment.text_hash,
      analysis: fragment.analysis_data
    }
  end
end
