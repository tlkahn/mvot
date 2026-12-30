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

  # A history belongs to the verse of the record, the history of a reading to the readings of its verse
  def back_fallback
    line = case @versionable
    when Reading then return [ "Readings", line_readings_path(@versionable.line) ]
    when Line then @versionable
    when Item then @versionable.original.line
    when Original, Translation then @versionable.line
    end
    line ? [ line.locus.presence || "Verse", line_path(line) ] : super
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
