class TranslationWorksController < ApplicationController
  before_action :set_translation_work, only: %i[ show edit update destroy ]

  # GET /translation_works or /translation_works.json
  def index
    @translation_works = TranslationWork.ordered_by_importance.includes(:translations, :work)
  end

  # GET /translation_works/1 or /translation_works/1.json
  def show
  end

  # GET /translation_works/new
  def new
    @translation_work = TranslationWork.new
  end

  # GET /translation_works/1/edit
  def edit
  end

  # POST /translation_works or /translation_works.json
  def create
    @translation_work = TranslationWork.new(translation_work_params)

    respond_to do |format|
      if @translation_work.save
        format.html { redirect_to @translation_work, notice: "Translation work was successfully created." }
        format.json { render :show, status: :created, location: @translation_work }
      else
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: @translation_work.errors, status: :unprocessable_entity }
      end
    end
  end

  # PATCH/PUT /translation_works/1 or /translation_works/1.json
  def update
    respond_to do |format|
      if @translation_work.update(translation_work_params)
        format.html { redirect_to @translation_work, notice: "Translation work was successfully updated.", status: :see_other }
        format.json { render :show, status: :ok, location: @translation_work }
      else
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: @translation_work.errors, status: :unprocessable_entity }
      end
    end
  end

  # DELETE /translation_works/1 or /translation_works/1.json
  def destroy
    @translation_work.destroy!

    respond_to do |format|
      format.html { redirect_to translation_works_path, notice: "Translation work was successfully destroyed.", status: :see_other }
      format.json { head :no_content }
    end
  end

  private
    # Use callbacks to share common setup or constraints between actions.
    def set_translation_work
      @translation_work = TranslationWork.find(params.expect(:id))
    end

    # A translation work and its forms belong to the list
    def back_fallback
      action_name == "index" ? super : [ "Translation Works", translation_works_path ]
    end

    # Only allow a list of trusted parameters through.
    def translation_work_params
      params.expect(translation_work: [ :work_id, :language, :translator, :publication, :importance, :meta ])
    end
end
