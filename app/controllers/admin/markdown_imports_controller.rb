module Admin
  class MarkdownImportsController < ApplicationController
    def new
      # Check if we should display a preview from cache
      if params[:preview_key].present?
        cache_key = "markdown_preview:#{params[:preview_key]}"
        @preview = Rails.cache.read(cache_key)
        Rails.cache.delete(cache_key) # Clean up after reading

        if @preview
          render :preview
        else
          redirect_to new_admin_markdown_import_path, alert: "Preview expired. Please try again."
        end
      end
      # Otherwise, show the form (default behavior)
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
        # Store preview in cache with a unique key
        preview_key = SecureRandom.hex(16)
        Rails.cache.write("markdown_preview:#{preview_key}", result, expires_in: 5.minutes)
        redirect_to new_admin_markdown_import_path(preview_key: preview_key)
      else
        redirect_to root_path, notice: "Imported #{result[:total_lines]} lines across #{result[:works_count]} works"
      end
    end
  end
end
