class OriginalsController < ApplicationController
  before_action :require_verified_user!
  before_action :set_original, only: %i[ show edit update destroy ]
  before_action :require_admin!, only: %i[ new create edit update destroy ]

  # GET /originals or /originals.json
  def index
    @originals = Original.all
  end

  # GET /originals/1 or /originals/1.json
  def show
  end

  # GET /originals/new
  def new
    @original = Original.new
  end

  # GET /originals/1/edit
  def edit
  end

  # POST /originals or /originals.json
  def create
    @original = Original.new(original_params)

    respond_to do |format|
      if @original.save
        format.html { redirect_to @original, notice: "Original was successfully created." }
        format.json { render :show, status: :created, location: @original }
      else
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: @original.errors, status: :unprocessable_entity }
      end
    end
  end

  # PATCH/PUT /originals/1 or /originals/1.json
  def update
    respond_to do |format|
      if @original.update(original_params)
        format.html { redirect_to @original, notice: "Original was successfully updated.", status: :see_other }
        format.json { render :show, status: :ok, location: @original }
      else
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: @original.errors, status: :unprocessable_entity }
      end
    end
  end

  # DELETE /originals/1 or /originals/1.json
  def destroy
    @original.destroy!

    respond_to do |format|
      format.html { redirect_to originals_path, notice: "Original was successfully destroyed.", status: :see_other }
      format.json { head :no_content }
    end
  end

  private
    # Use callbacks to share common setup or constraints between actions.
    def set_original
      @original = Original.find(params.expect(:id))
    end

    # Only allow a list of trusted parameters through.
    def original_params
      params.expect(original: [ :line_id, :original, :seq, :start_char, :end_char ])
    end
end
