class HistoriesController < ApplicationController
  # GET /lines/:line_id/history
  def show
    @line = Line.find_by(id: params[:line_id])
    return redirect_to root_path, alert: "Record not found." unless @line

    @versions = @line.version_history
  end

  private

  def back_fallback
    @line ? [ @line.locus.presence || "Verse", line_path(@line) ] : super
  end
end
