class ManuscriptsController < ApplicationController
  before_action :set_work, only: %i[ new create ]
  before_action :set_manuscript, only: %i[ show edit update destroy readings ]

  # GET /works/:work_id/manuscripts
  def index
    if params[:work_id].present?
      @work = Work.find(params[:work_id])
      @manuscripts = @work.manuscripts.order(Arel.sql("sort_key(title)"), :id)
    else
      @manuscripts = Manuscript.includes(:work).order(Arel.sql("sort_key(works.name), sort_key(manuscripts.title), manuscripts.id"))
    end
  end

  # GET /manuscripts/1
  def show
  end

  # GET /manuscripts/1/readings
  def readings
    @readings = @manuscript.readings.includes(:line).preload(line: :manuscript_lines).order(Arel.sql("lines.locus NULLS LAST, readings.lemma_occurrence NULLS LAST, readings.id"))
  end

  # GET /works/:work_id/manuscripts/new
  def new
    @manuscript = @work.manuscripts.build
  end

  # GET /manuscripts/1/edit
  def edit
  end

  # POST /works/:work_id/manuscripts
  def create
    @manuscript = @work.manuscripts.build(manuscript_params)

    respond_to do |format|
      if @manuscript.save
        format.html { redirect_to @manuscript, notice: "Manuscript was successfully created." }
        format.json { render :show, status: :created, location: @manuscript }
      else
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: @manuscript.errors, status: :unprocessable_entity }
      end
    end
  end

  # PATCH/PUT /manuscripts/1
  def update
    respond_to do |format|
      if @manuscript.update(manuscript_params)
        format.html { redirect_to @manuscript, notice: "Manuscript was successfully updated.", status: :see_other }
        format.json { render :show, status: :ok, location: @manuscript }
      else
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: @manuscript.errors, status: :unprocessable_entity }
      end
    end
  end

  # DELETE /manuscripts/1
  def destroy
    @manuscript.destroy!

    respond_to do |format|
      format.html { redirect_to work_manuscripts_path(@manuscript.work), notice: "Manuscript was successfully destroyed.", status: :see_other }
      format.json { head :no_content }
    end
  end

  private
    def set_work
      @work = Work.find(params[:work_id])
    end

    def set_manuscript
      @manuscript = Manuscript.find(params.expect(:id))
    end

    # A manuscript and a new one belong to the manuscripts of the work, the other pages to the manuscript
    def back_fallback
      if @manuscript&.persisted? && action_name.in?(%w[edit update readings])
        [ @manuscript.title.presence || "Manuscript", manuscript_path(@manuscript) ]
      elsif action_name != "index" && (work = @manuscript&.work || @work)
        [ "Manuscripts", work_manuscripts_path(work) ]
      else
        super
      end
    end

    def manuscript_params
      permitted = params.expect(manuscript: [
        :title,
        :folios_count,
        :pages_count,
        :completeness,
        :condition,
        :material,
        :identifiers,
        :physical_attributes,
        :institution_info,
        :content_notes,
        :preservation_notes
      ])

      # Parse JSON strings from form textareas into proper hashes
      %i[identifiers physical_attributes institution_info content_notes preservation_notes].each do |json_field|
        if permitted[json_field].is_a?(String)
          begin
            permitted[json_field] = JSON.parse(permitted[json_field])
          rescue JSON::ParserError
            # Leave as-is if invalid JSON, let validation handle it
          end
        end
      end

      permitted
    end
end
