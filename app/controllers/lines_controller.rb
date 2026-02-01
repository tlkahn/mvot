class LinesController < ApplicationController
  before_action :require_verified_user!
  before_action :set_line, only: %i[ show edit update destroy export_latex adopt_variant unadopt_variant ]
  before_action :set_work, only: %i[index new create]
  before_action :require_admin!, only: %i[ new create edit update destroy ingest adopt_variant unadopt_variant ]

  # GET /lines or /lines.json
  def index
    if params[:chapter].present?
      # Filter by specific chapter, excluding lines without locus
      # NOTE: Regex pattern expects ASCII-only work abbreviations in locus (e.g., "SS 1.1" not "ŚS 1.1")
      # MarkdownImporter should use ASCII characters only for book abbreviations in verse numberings
      chapter_num = params[:chapter].to_i

      # Convert to Devanagari numeral for matching
      devanagari_chapter = convert_to_devanagari(chapter_num)

      @lines = @work.lines.includes(:translations, :readings, originals: :items)
                     .where("locus ~ ? OR locus ~ ?",
                            "^\\w+ #{chapter_num}[,.]",
                            "^\\w+ #{devanagari_chapter}[,.]")
                     .order(id: :asc)
      @current_chapter = chapter_num
    else
      # Show all lines
      @lines = @work.lines.includes(:translations, :readings, originals: :items).order(id: :asc)
    end

    # Precompute readings counts for all lines (since readings are eager loaded)
    @readings_counts = @lines.each_with_object({}) do |line, hash|
      hash[line.id] = line.readings.size
    end

    # Get available chapters for navigation
    @available_chapters = @work.lines.where.not(locus: [ nil, "" ])
                                .where("locus ~ ?", "^\\w+ [०-९\\d]+[,.]")
                                .pluck(:locus)
                                .map { |locus|
                                  # Try ASCII digits first
                                  match = locus.match(/^\w+ (\d+)[,.]/)
                                  next match[1].to_i if match

                                  # Try Devanagari numerals
                                  match = locus.match(/^\w+ ([०-९]+)[,.]/)
                                  match ? convert_from_devanagari(match[1]) : nil
                                }
                                .compact
                                .uniq
                                .sort
  end

  def ingest
    @line = Line.includes(originals: :items).find(params[:id])
    @work = @line.work
    force_reanalyze = params[:force] == "true"

    Rails.logger.info "=== LinesController#ingest called for Line object with id #{@line.id} ==="
    Rails.logger.info "Line has originals: #{@line.originals.exists?}"
    Rails.logger.info "Force re-analyze: #{force_reanalyze}"

    if force_reanalyze || !@line.originals.exists?
      # Enqueue background job for long-running LLM analysis
      Rails.logger.info "Enqueuing LineAnalysisJob for line #{@line.id}"
      LineAnalysisJob.perform_later(@line.id, force: force_reanalyze)

      # Return immediately with a processing message
      # The job will broadcast the results via Turbo Stream when complete
      @processing = true
    end

    Rails.logger.info "=== LinesController#ingest finished for line #{@line.id} ==="

    # Precompute readings count for this line
    @readings_counts = { @line.id => @line.readings.count }

    respond_to do |format|
      format.turbo_stream
      format.html { render partial: "lines/decomp_dash", locals: { line: @line } }
    end
  end

  # POST /lines/analyze_text
  # Analyze arbitrary Sanskrit text and return decomposed HTML or JSON
  # Uses cached analysis from SanskritFragment if available
  # Supports both HTML and JSON responses via content negotiation
  def analyze_text
    text = params[:text]

    if text.blank?
      respond_to do |format|
        format.html { render plain: "No text provided", status: :bad_request }
        format.json { render json: { error: "No text provided" }, status: :bad_request }
      end
      return
    end

    # Find or create cached analysis
    fragment = SanskritFragment.find_or_analyze(text)

    if fragment.nil? || fragment.analysis_data.blank?
      respond_to do |format|
        format.html { render plain: "Analysis failed", status: :unprocessable_entity }
        format.json { render json: { error: "Analysis failed" }, status: :unprocessable_entity }
      end
      return
    end

    respond_to do |format|
      format.html do
        # Build HTML from cached analysis data
        html = build_decomposed_html(fragment.analysis_data)
        render html: html.html_safe
      end
      format.json do
        render json: {
          text: fragment.text,
          analysis: fragment.analysis_data
        }
      end
    end
  rescue StandardError => e
    respond_to do |format|
      format.html { render plain: "Analysis failed: #{e.message}", status: :unprocessable_entity }
      format.json { render json: { error: "Analysis failed: #{e.message}" }, status: :unprocessable_entity }
    end
  end

  # GET /lines/1 or /lines/1.json
  def show
    @line = Line.includes(originals: :items).find(params[:id])
  end

  # GET /lines/new
  def new
    @line = @work.lines.build
  end

  # GET /lines/1/edit
  def edit
    # Eager load translations for the form
    @line = Line.includes(:translations).find(params[:id])
  end

  # POST /lines or /lines.json
  def create
    @line = @work.lines.build(line_params)

    respond_to do |format|
      if @line.save
        format.html { redirect_to @line, notice: "Line was successfully created." }
        format.json { render :show, status: :created, location: @line }
      else
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: @line.errors, status: :unprocessable_entity }
      end
    end
  end

  # PATCH/PUT /lines/1 or /lines/1.json
  def update
    respond_to do |format|
      if @line.update(line_params)
        format.html {
          redirect_to work_lines_path(@line.work, chapter: @line.chapter, anchor: "line-#{@line.id}"),
                      notice: "Line was successfully updated.",
                      status: :see_other
        }
        format.json { render :show, status: :ok, location: @line }
      else
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: @line.errors, status: :unprocessable_entity }
      end
    end
  end

  # DELETE /lines/1 or /lines/1.json
  def destroy
    work = @line.work
    @line.destroy!

    respond_to do |format|
      format.html { redirect_to work_lines_path(work), notice: "Line was successfully destroyed." }
      format.json { head :no_content }
    end
  end

  # POST /lines/:id/adopt_variant
  # Adopts a reading variant as the editor's choice
  def adopt_variant
    lemma_text = params[:lemma_text]
    reading_text = params[:reading_text]

    if lemma_text.blank? || reading_text.blank?
      respond_to do |format|
        format.html { redirect_to line_readings_path(@line), alert: "Missing lemma or reading text" }
        format.json { render json: { error: "Missing lemma or reading text" }, status: :unprocessable_entity }
      end
      return
    end

    @line.adopt_variant!(lemma_text, reading_text)

    respond_to do |format|
      format.html { redirect_to line_readings_path(@line), notice: "Adopted reading: #{reading_text}" }
      format.turbo_stream
      format.json { render json: { adopted: true, lemma_text: lemma_text, reading_text: reading_text } }
    end
  end

  # DELETE /lines/:id/unadopt_variant
  # Removes adoption of a reading variant
  def unadopt_variant
    lemma_text = params[:lemma_text]

    if lemma_text.blank?
      respond_to do |format|
        format.html { redirect_to line_readings_path(@line), alert: "Missing lemma text" }
        format.json { render json: { error: "Missing lemma text" }, status: :unprocessable_entity }
      end
      return
    end

    @line.unadopt_variant!(lemma_text)

    respond_to do |format|
      format.html { redirect_to line_readings_path(@line), notice: "Removed adoption for lemma: #{lemma_text}" }
      format.turbo_stream
      format.json { render json: { unadopted: true, lemma_text: lemma_text } }
    end
  end

  # GET /lines/1/export_latex
  def export_latex
    # Get export options from params with defaults
    options = {}
    options[:script] = params[:script].to_sym if params[:script].present?
    options[:include_apparatus] = params[:include_apparatus] == "true" if params[:include_apparatus].present?
    options[:include_notes] = params[:include_notes] == "true" if params[:include_notes].present?
    options[:include_translations] = params[:include_translations] == "true" if params[:include_translations].present?

    # Create exporter and generate LaTeX
    exporter = LatexExporter.new(@line, options)
    latex_content = exporter.export

    # Generate filename based on locus or ID
    filename = if @line.locus.present?
                 @line.locus.parameterize
    else
                 "line-#{@line.id}"
    end

    # Send as downloadable file
    send_data latex_content,
              filename: "#{filename}.tex",
              type: "application/x-tex",
              disposition: "attachment"
  end

  private
    def set_work
      @work = Work.find(params[:work_id])
    end

    # Use callbacks to share common setup or constraints between actions.
    def set_line
      @line = Line.find(params.expect(:id))
    end

    # Only allow a list of trusted parameters through.
    def line_params
      params.require(:line).permit(
        :locus, :raw_line, :iast, :translation_en, :critical_apparatus, :meta,
        translations_attributes: [ :id, :content, :translation_work_id, :display_order, :_destroy ]
      )
    end

    # Build decomposed HTML from parsed analysis payload
    def build_decomposed_html(payload)
      html = []
      payload.each_with_index do |group, gi|
        items = group.fetch("items").flatten.compact
        items.each_with_index do |it, ii|
          html << '<span class="hyphen">-</span>' if ii > 0
          form = ERB::Util.html_escape(it.fetch("form"))
          lemma = ERB::Util.html_escape(it.fetch("lemma"))
          pos = ERB::Util.html_escape(it.fetch("pos"))
          gram = ERB::Util.html_escape(it.fetch("gram"))
          gloss = ERB::Util.html_escape(it.fetch("gloss"))
          iast = ERB::Util.html_escape(it["lemma_iast"] || it["iast"] || "")

          html << %(<a href="#" class="token" data-form="#{form}" data-lemma="#{lemma}" data-pos="#{pos}" data-gram="#{gram}" data-gloss="#{gloss}" data-iast="#{iast}">#{form}</a>)
        end
        html << '<span class="pada-gap"></span>' if gi < payload.size - 1
      end
      html.join
    end

    # Convert ASCII digits to Devanagari numerals
    def convert_to_devanagari(num)
      num.to_s.tr("0-9", "०-९")
    end

    # Convert Devanagari numerals to ASCII digits
    def convert_from_devanagari(str)
      str.tr("०-९", "0-9").to_i
    end
end
