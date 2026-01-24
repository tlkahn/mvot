module Admin
  class TransliterationsController < ApplicationController
    # Require admin for browser requests only
    before_action :require_admin!, if: :browser_request?

    # API key authentication for external clients
    skip_before_action :verify_authenticity_token, only: [ :text ], if: :valid_api_key?
    before_action :authenticate_api_request!, only: [ :text ], unless: :browser_request?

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

    private

    def extract_api_key
      key = request.headers["X-API-Key"]
      return key if key.present?

      auth_header = request.headers["Authorization"]
      if auth_header.present? && auth_header.start_with?("Bearer ")
        return auth_header.delete_prefix("Bearer ").strip
      end

      nil
    end

    def valid_api_key?
      configured_key = ENV["SANSKRIT_API_KEY"]
      return false if configured_key.blank?

      provided_key = extract_api_key
      return false if provided_key.blank?

      ActiveSupport::SecurityUtils.secure_compare(configured_key, provided_key)
    end

    def browser_request?
      request.get? || request.headers["X-CSRF-Token"].present?
    end

    def authenticate_api_request!
      return if valid_api_key?

      render json: { error: "Invalid or missing API key" }, status: :unauthorized
    end
  end
end
