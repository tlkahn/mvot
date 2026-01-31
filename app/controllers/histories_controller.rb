class HistoriesController < ApplicationController
  before_action :set_versionable

  def show
    @versions = @versionable.version_history
  end

  private

  def set_versionable
    @versionable = find_versionable
    unless @versionable
      redirect_to root_path, alert: "Record not found."
    end
  end

  def find_versionable
    if params[:line_id]
      Line.find_by(id: params[:line_id])
    elsif params[:item_id]
      Item.find_by(id: params[:item_id])
    elsif params[:reading_id]
      Reading.find_by(id: params[:reading_id])
    elsif params[:translation_id]
      Translation.find_by(id: params[:translation_id])
    elsif params[:original_id]
      Original.find_by(id: params[:original_id])
    end
  end
end
