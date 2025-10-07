class SearchController < ApplicationController
  def index
    @query = params[:q].to_s.strip
    @results = SearchService.new(@query).search

    respond_to do |format|
      format.html # search/index.html.erb
      format.json { render json: @results }
    end
  end
end
