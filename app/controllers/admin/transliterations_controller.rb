module Admin
  class TransliterationsController < ApplicationController
    before_action :require_admin!

    def text
      text = params[:text]
      from = params[:from] || "Devanagari"
      to = params[:to] || "IAST"

      if text.blank?
        render json: { error: "text is required" }, status: :unprocessable_entity
        return
      end

      service = TransliterationService.new
      result = service.transliterate(text, from: from, to: to)
      puts "result: #{result}"
      render json: { transliterated: result, from: from, to: to }
    rescue TransliterationService::TransliterationError => e
      render json: { error: e.message }, status: :unprocessable_entity
    end

    def convert
      file_path = params[:file_path]
      from = params[:from] || "Devanagari"
      to = params[:to] || "IAST"

      if file_path.blank?
        render json: { error: "file_path is required" }, status: :unprocessable_entity
        return
      end

      service = TransliterationService.new
      result = service.transliterate_file_in_place(file_path, from: from, to: to)

      render json: {
        success: true,
        file_path: result[:file_path],
        backup_path: result[:backup_path],
        from: from,
        to: to
      }
    rescue TransliterationService::TransliterationError => e
      render json: { error: e.message }, status: :unprocessable_entity
    end
  end
end
