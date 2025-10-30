class WorksController < ApplicationController
  before_action :set_work, only: %i[ show edit update destroy ]
  before_action :require_admin!, only: %i[ new create edit update destroy edit_all update_all ]
  before_action :check_work_visibility, only: %i[ show ]

  # GET /works or /works.json
  def index
    # Guests see only free works, premium users see free + premium, admins see all
    works = if admin?
      Work.all
    elsif premium_user?
      Work.where(visibility: [ :free, :premium ])
    else
      Work.where(visibility: :free)
    end

    works = works.order(:category, :subcategory, :name)

    if params[:subcategory].present?
      works = works.where(subcategory: params[:subcategory])
      @filtered_subcategory = params[:subcategory]
    end

    @works_by_category = works.group_by(&:category)
  end

  # GET /works/1 or /works/1.json
  def show
  end

  # GET /works/new
  def new
    @work = Work.new
  end

  # GET /works/1/edit
  def edit
  end

  # GET /works/edit_all
  def edit_all
    @works = Work.order(:category, :subcategory, :name)
  end

  # PATCH /works/update_all
  def update_all
    works_params = params.fetch(:works, {})
    success_count = 0
    error_count = 0

    works_params.each do |id, attributes|
      work = Work.find(id)
      if work.update(attributes.permit(:name, :slug, :category, :subcategory, :meta, :visibility))
        success_count += 1
      else
        error_count += 1
      end
    end

    respond_to do |format|
      if error_count.zero?
        format.html { redirect_to works_path, notice: "Successfully updated #{success_count} work(s)." }
      else
        format.html { redirect_to edit_all_works_path, alert: "Updated #{success_count} work(s), but #{error_count} failed." }
      end
    end
  end

  # POST /works or /works.json
  def create
    @work = Work.new(work_params)

    respond_to do |format|
      if @work.save
        format.html { redirect_to @work, notice: "Work was successfully created." }
        format.json { render :show, status: :created, location: @work }
      else
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: @work.errors, status: :unprocessable_entity }
      end
    end
  end

  # PATCH/PUT /works/1 or /works/1.json
  def update
    respond_to do |format|
      if @work.update(work_params)
        format.html { redirect_to @work, notice: "Work was successfully updated.", status: :see_other }
        format.json { render :show, status: :ok, location: @work }
      else
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: @work.errors, status: :unprocessable_entity }
      end
    end
  end

  # DELETE /works/1 or /works/1.json
  def destroy
    @work.destroy!

    respond_to do |format|
      format.html { redirect_to works_path, notice: "Work was successfully destroyed.", status: :see_other }
      format.json { head :no_content }
    end
  end

  private
    # Use callbacks to share common setup or constraints between actions.
    def set_work
      @work = Work.find(params.expect(:id))
    end

    # Only allow a list of trusted parameters through.
    def work_params
      params.expect(work: [ :name, :slug, :category, :subcategory, :meta, :visibility ])
    end

    def check_work_visibility
      # Admins can see all works
      return if admin?

      # Premium users can see free and premium works
      return if premium_user? && (@work.free? || @work.premium?)

      # Verified and guest users can only see free works
      return if @work.free?

      # Otherwise, redirect with an error
      redirect_to root_path, alert: "You don't have permission to view this work."
    end
end
