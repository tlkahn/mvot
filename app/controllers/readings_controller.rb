class ReadingsController < ApplicationController
  before_action :require_verified_user!
  before_action :set_reading, only: %i[show edit update destroy generate_editorial_notes]
  before_action :set_line, only: %i[new create]
  before_action :require_admin!, only: %i[ new create edit update destroy generate_editorial_notes ]

  # GET /readings or /readings.json
  # GET /lines/:line_id/readings (scoped to line)
  def index
    if params[:line_id]
      @line = Line.find(params[:line_id])
      @readings = @line.readings.includes(:manuscript).by_position
      @reading_variants = @line.reading_variants_by_iast_position
      @next_line = @line.next_line
      @previous_line = @line.previous_line
    else
      @readings = Reading.includes(:manuscript, :line).order(created_at: :desc)
      @reading_variants = ReadingVariant.group_readings(@readings)
    end
  end

  # GET /readings/1 or /readings/1.json
  def show
  end

  # GET /lines/:line_id/readings/new
  def new
    @reading = @line.readings.build
  end

  # GET /readings/1/edit
  def edit
    @return_to = request.referer
  end

  # POST /lines/:line_id/readings or /lines/:line_id/readings.json
  def create
    @reading = @line.readings.build(reading_params)

    respond_to do |format|
      if @reading.save
        format.html { redirect_to line_readings_path(@reading.line), notice: "Reading was successfully created." }
        format.json { render :show, status: :created, location: @reading }
      else
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: @reading.errors, status: :unprocessable_entity }
      end
    end
  end

  # PATCH/PUT /readings/1 or /readings/1.json
  def update
    respond_to do |format|
      if @reading.update(reading_params)
        redirect_url = params[:return_to].presence || @reading
        format.html { redirect_to redirect_url, notice: "Reading was successfully updated." }
        format.json { render :show, status: :ok, location: @reading }
      else
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: @reading.errors, status: :unprocessable_entity }
      end
    end
  end

  # DELETE /readings/1 or /readings/1.json
  def destroy
    line = @reading.line
    @reading.destroy!

    respond_to do |format|
      format.html { redirect_to line_readings_path(line), status: :see_other, notice: "Reading was successfully destroyed." }
      format.json { head :no_content }
    end
  end

  # POST /readings/:id/generate_editorial_notes
  def generate_editorial_notes
    line = @reading.line
    force = params[:force] == "true"

    Rails.logger.info "=== ReadingsController#generate_editorial_notes called for Reading #{@reading.id} ==="
    Rails.logger.info "Force regenerate: #{force}"

    # Enqueue background job for long-running LLM analysis
    EditorialNotesJob.perform_later(@reading.id, force: force)

    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.replace(
          "reading-#{@reading.id}-ai-btn",
          partial: "readings/ai_notes_button",
          locals: { reading: @reading, loading: true }
        )
      end
      format.html { redirect_to line_readings_path(line), notice: "Generating editorial notes..." }
      format.json { render json: { success: true, message: "Job enqueued", reading_id: @reading.id } }
    end
  end

  private

  def set_reading
    @reading = Reading.find(params.expect(:id))
  end

  def set_line
    @line = Line.find(params.expect(:line_id))
  end

  def reading_params
    permitted = params.expect(reading: [
      :manuscript_id, :lemma_text, :reading_text, :lemma_occurrence,
      :certainty, :witness_type, :folio_reference,
      :scripts, :lemma_context, :textual_features, :apparatus_notes,
      :collation_data, :images, :pdf_link, :editorial_notes
    ])

    # Parse JSON string fields that come from text areas
    json_fields = %i[scripts lemma_context textual_features apparatus_notes collation_data images pdf_link]
    json_fields.each do |field|
      if permitted[field].is_a?(String) && permitted[field].present?
        permitted[field] = JSON.parse(permitted[field])
      end
    rescue JSON::ParserError
      # Leave as-is if invalid JSON; model validation will catch it
    end

    permitted
  end
end
