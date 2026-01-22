class WorksController < ApplicationController
  before_action :require_verified_user!
  before_action :set_work, only: %i[ show edit update destroy export_latex export_pdf generate_pdf generate_latex ]
  before_action :require_admin!, only: %i[ new create edit update destroy edit_all update_all ]

  # GET /works or /works.json
  def index
    works = Work.where.not(visibility: :hidden).order(:category, :subcategory, :name)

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
    @work.user = current_user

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

  # GET /works/1/export_latex
  def export_latex
    # Get export options from params with defaults
    options = {}
    options[:script] = params[:script].to_sym if params[:script].present?
    options[:include_apparatus] = params[:include_apparatus] == "true" if params[:include_apparatus].present?
    options[:include_notes] = params[:include_notes] == "true" if params[:include_notes].present?
    options[:include_translations] = params[:include_translations] == "true" if params[:include_translations].present?
    options[:include_bibliography] = params[:include_bibliography] != "false"  # Default to true
    options[:bibliography_style] = params[:bibliography_style].to_sym if params[:bibliography_style].present?
    options[:print_bibliography] = params[:print_bibliography] != "false"  # Default to true

    # Create exporter and generate LaTeX
    exporter = LatexExporter.new(@work, options)
    latex_content = exporter.export

    # Send as downloadable file - sanitize filename to prevent path traversal
    send_data latex_content,
              filename: "#{sanitize_filename(@work.slug || @work.name.parameterize)}.tex",
              type: "application/x-tex",
              disposition: "attachment"
  end

  # GET /works/1/export_pdf
  # Displays the export UI with options to download PDF and set line limit
  def export_pdf
    # Store export options in session for later use
    session[:pdf_export_options] = {
      script: params[:script],
      include_apparatus: params[:include_apparatus],
      include_notes: params[:include_notes],
      include_translations: params[:include_translations]
    }

    # Render the export UI view
    render :export_pdf
  end

  # POST /works/1/generate_pdf
  # Generates and downloads the PDF with specified options
  def generate_pdf
    # Get export options from params with defaults
    options = {}
    options[:script] = params[:script].to_sym if params[:script].present?
    options[:include_apparatus] = params[:include_apparatus] == "true" if params[:include_apparatus].present?
    options[:include_notes] = params[:include_notes] == "true" if params[:include_notes].present?
    options[:include_translations] = params[:include_translations] == "true" if params[:include_translations].present?
    options[:include_bibliography] = params[:include_bibliography] != "false"  # Default to true
    options[:bibliography_style] = params[:bibliography_style].to_sym if params[:bibliography_style].present?
    options[:print_bibliography] = params[:print_bibliography] != "false"  # Default to true
    options[:max_line_id] = params[:max_line_id].to_i if params[:max_line_id].present? && params[:max_line_id].to_i > 0
    options[:title] = params[:title] if params[:title].present?
    options[:author] = params[:author] if params[:author].present?

    # Create exporter and generate LaTeX
    exporter = LatexExporter.new(@work, options)
    latex_content = exporter.export

    # Generate unique filename - sanitize to prevent path traversal
    base_filename = sanitize_filename(@work.slug || @work.name.parameterize)
    timestamp = Time.current.to_i
    tex_filename = "#{base_filename}_#{timestamp}.tex"
    pdf_filename = "#{base_filename}_#{timestamp}.pdf"

    # Ensure tmp directory exists
    tmp_dir = Rails.root.join("tmp", "latex_exports")
    FileUtils.mkdir_p(tmp_dir)

    tex_path = tmp_dir.join(tex_filename)
    pdf_path = tmp_dir.join(pdf_filename)

    begin
      # Write LaTeX file to tmp directory
      File.write(tex_path, latex_content)

      # Compile with xelatex and biber for bibliography support
      # Standard LaTeX + biblatex compilation sequence:
      # 1. xelatex (first pass - generates initial .aux/.bcf)
      # 2. xelatex (second pass - generates .bcf with citation keys)
      # 3. biber (processes bibliography using .bcf)
      # 4. xelatex (third pass - includes bibliography)
      # 5. xelatex (fourth pass - resolves all cross-references)

      # First two passes: generate proper .bcf file with citation keys
      2.times do
        system("xelatex", "-interaction=batchmode", "-halt-on-error", "-output-directory=#{tmp_dir}", tex_path.to_s, out: File::NULL, err: File::NULL)
      end

      # Run biber to process bibliography (if bibliography is included)
      if options[:include_bibliography]
        # Get the base filename without extension for biber
        base_name = File.basename(tex_filename, ".tex")
        system("biber", "--output-directory=#{tmp_dir}", base_name, out: File::NULL, err: File::NULL, chdir: tmp_dir.to_s)
      end

      # Final passes: include bibliography and resolve references
      2.times do
        system("xelatex", "-interaction=batchmode", "-halt-on-error", "-output-directory=#{tmp_dir}", tex_path.to_s, out: File::NULL, err: File::NULL)
      end

      # Check if PDF was generated successfully
      if File.exist?(pdf_path)
        # Read PDF into memory before cleanup
        pdf_data = File.read(pdf_path)

        # Clean up temporary files
        [ tex_path, pdf_path,
          tmp_dir.join("#{base_filename}_#{timestamp}.aux"),
          tmp_dir.join("#{base_filename}_#{timestamp}.log"),
          tmp_dir.join("#{base_filename}_#{timestamp}.out"),
          tmp_dir.join("#{base_filename}_#{timestamp}.bbl"),
          tmp_dir.join("#{base_filename}_#{timestamp}.bcf"),
          tmp_dir.join("#{base_filename}_#{timestamp}.blg"),
          tmp_dir.join("#{base_filename}_#{timestamp}.run.xml") ].each do |file|
          File.delete(file) if File.exist?(file)
        end

        # Send the PDF file
        send_data pdf_data,
                  filename: "#{base_filename}.pdf",
                  type: "application/pdf",
                  disposition: "attachment"
      else
        # PDF generation failed - check log file for errors
        log_path = tmp_dir.join("#{base_filename}_#{timestamp}.log")
        error_msg = if File.exist?(log_path)
          log_content = File.read(log_path)
          "Failed to generate PDF. LaTeX compilation error: #{log_content.lines.grep(/^!/).first(5).join("\n")}"
        else
          "Failed to generate PDF. Please ensure xelatex is installed and the LaTeX content is valid."
        end

        render plain: error_msg, status: :internal_server_error
      end
    rescue => e
      render plain: "Error generating PDF: #{e.message}", status: :internal_server_error
    end
  end

  # POST /works/1/generate_latex
  # Generates and downloads the LaTeX source with specified options
  def generate_latex
    # Get export options from params with defaults
    options = {}
    options[:script] = params[:script].to_sym if params[:script].present?
    options[:include_apparatus] = params[:include_apparatus] == "true" if params[:include_apparatus].present?
    options[:include_notes] = params[:include_notes] == "true" if params[:include_notes].present?
    options[:include_translations] = params[:include_translations] == "true" if params[:include_translations].present?
    options[:include_bibliography] = params[:include_bibliography] != "false"  # Default to true
    options[:bibliography_style] = params[:bibliography_style].to_sym if params[:bibliography_style].present?
    options[:print_bibliography] = params[:print_bibliography] != "false"  # Default to true
    options[:max_line_id] = params[:max_line_id].to_i if params[:max_line_id].present? && params[:max_line_id].to_i > 0
    options[:title] = params[:title] if params[:title].present?
    options[:author] = params[:author] if params[:author].present?

    # Create exporter and generate LaTeX
    exporter = LatexExporter.new(@work, options)
    latex_content = exporter.export

    # Generate filename - sanitize to prevent path traversal
    base_filename = sanitize_filename(@work.slug || @work.name.parameterize)

    # Send the LaTeX file
    send_data latex_content,
              filename: "#{base_filename}.tex",
              type: "text/plain",
              disposition: "attachment"
  rescue => e
    render plain: "Error generating LaTeX: #{e.message}", status: :internal_server_error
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

    # Sanitize filename to prevent path traversal attacks
    # Only allows alphanumeric, hyphens, underscores, and dots
    def sanitize_filename(filename)
      # Remove any path separators and keep only safe characters
      filename.gsub(/[^0-9A-Za-z.\-_]/, "_").gsub(/\.\.+/, ".")
    end
end
