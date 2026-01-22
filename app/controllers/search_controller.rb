class SearchController < ApplicationController
  before_action :require_verified_user!

  def index
    @query = params[:q].to_s.strip
    @results = SearchService.new(@query).search

    respond_to do |format|
      format.html # search/index.html.erb
      format.json { render json: @results }
    end
  end

  def analyze
    query = params[:q].to_s.strip

    if query.blank?
      render json: { error: "Query cannot be blank" }, status: :bad_request
      return
    end

    result = SearchService.new(query).analyze_sanskrit_fragment

    render json: result
  rescue => e
    Rails.logger.error "Sanskrit analysis error: #{e.message}"
    render json: { error: e.message }, status: :unprocessable_entity
  end
end
