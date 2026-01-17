module Admin
  class MarkdownImportsController < ApplicationController
    before_action :require_admin!

    def new
      # Show the form
    end

    def create
      if params[:markdown_text].blank?
        redirect_to new_admin_markdown_import_path, alert: "Please enter markdown text"
        return
      end

      markdown_text = params[:markdown_text]
      dry_run = params[:dry_run] == "1"

      result = MarkdownImporter.new(markdown_text).run(dry_run: dry_run)

      if dry_run
        # Render preview directly instead of redirecting
        @preview = result
        render :preview
      else
        redirect_to root_path, notice: "Imported #{result[:total_lines]} lines across #{result[:works_count]} works"
      end
    end
  end
end
