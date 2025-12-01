class ReadingsController < ApplicationController
  before_action :set_reading, only: %i[show edit update destroy]
  before_action :set_line, only: %i[new create]

  # GET /readings or /readings.json
  # GET /lines/:line_id/readings (scoped to line)
  def index
    if params[:line_id]
      @line = Line.find(params[:line_id])
      @readings = @line.readings.includes(:manuscript).by_position
      @reading_variants = @line.reading_variants
      # Sort variants by their actual position in the IAST line to match highlight order
      if @line.iast.present?
        @reading_variants = @reading_variants.sort_by { |v| @line.iast.index(v.lemma_text) || Float::INFINITY }
      end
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
        format.html { redirect_to @reading, notice: "Reading was successfully updated." }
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

  private

  def set_reading
    @reading = Reading.find(params.expect(:id))
  end

  def set_line
    @line = Line.find(params.expect(:line_id))
  end

  def reading_params
    params.expect(reading: [
      :manuscript_id, :lemma_text, :reading_text, :lemma_occurrence,
      :certainty, :witness_type, :folio_reference,
      :scripts, :lemma_context, :textual_features, :apparatus_notes,
      :collation_data, :images, :pdf_link, :editorial_notes
    ])
  end
end
