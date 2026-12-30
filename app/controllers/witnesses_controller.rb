# One verse in one manuscript: what each line reads, and the text of the edition
class WitnessesController < ApplicationController
  include WitnessChoice

  # GET /lines/:line_id/witnesses/:manuscript_id
  def show
    @line = Line.find(params[:line_id])
    @manuscript = @line.work.manuscripts.find(params[:manuscript_id])
    @manuscript_lines = @line.lines_in(@manuscript)
  end

  private

  def back_fallback = verse_in_its_chapter(@line)
end
