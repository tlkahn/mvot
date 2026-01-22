class ItemsController < ApplicationController
  before_action :require_verified_user!
  before_action :set_item, only: %i[ show edit update destroy ]
  before_action :require_admin!, only: %i[ new create edit update destroy ]

  # GET /items or /items.json
  def index
    @items = Item.all
  end

  # GET /items/1 or /items/1.json
  def show
  end

  # GET /items/new
  def new
    @item = Item.new
  end

  # GET /items/1/edit
  def edit
  end

  # POST /items or /items.json
  def create
    @item = Item.new(item_params)

    respond_to do |format|
      if @item.save
        format.html { redirect_to @item, notice: "Item was successfully created." }
        format.json { render :show, status: :created, location: @item }
      else
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: @item.errors, status: :unprocessable_entity }
      end
    end
  end

  # PATCH/PUT /items/1 or /items/1.json
  def update
    respond_to do |format|
      if @item.update(item_params)
        format.html { redirect_to @item, notice: "Item was successfully updated.", status: :see_other }
        format.json { render :show, status: :ok, location: @item }
      else
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: @item.errors, status: :unprocessable_entity }
      end
    end
  end

  # DELETE /items/1 or /items/1.json
  def destroy
    @item.destroy!

    respond_to do |format|
      format.html { redirect_to items_path, notice: "Item was successfully destroyed.", status: :see_other }
      format.json { head :no_content }
    end
  end

  def browse
    query = params[:lemma].to_s.strip
    return render json: { error: "lemma param is required" }, status: :bad_request unless query.present?

    if (lemma_rec = Lemma.find_by(lemma: query)) && lemma_rec.definition_html.present?
      @combined_html = lemma_rec.definition_html
      return render layout: false
    end

    begin
      client = SanskritScraper::Client.new(logger: logger)
      @combined_html = client.scrape_combined(query)

      if @combined_html.present?
        lemma_rec = Lemma.find_or_create_by(lemma: query) do |record|
          record.definition_html = @combined_html
          record.iast = query
        end
        # Only update if it's a new record or needs updating
        if lemma_rec.definition_html != @combined_html
          lemma_rec.update!(definition_html: @combined_html, iast: query)
        end

      end
    rescue SanskritScraper::Error => e
      flash[:alert] = "Scraping failed: #{e.message}"
      logger.error e.message
      @combined_html = nil
    end

    render layout: false
  end

  private
    # Use callbacks to share common setup or constraints between actions.
    def set_item
      @item = Item.find(params.expect(:id))
    end

    # Only allow a list of trusted parameters through.
    def item_params
      params.expect(item: [ :original_id, :seq, :form, :lemma, :pos, :gram, :gloss, :notes ])
    end
end
