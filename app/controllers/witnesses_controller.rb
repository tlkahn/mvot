# One verse in one manuscript: the image, what each line reads, and the text of the edition
class WitnessesController < ApplicationController
  include WitnessChoice

  # GET /lines/:line_id/witnesses/:manuscript_id
  # ?page= is the page to start with, and ?reading= the reading whose old image is shown
  def show
    @line = Line.find(params[:line_id])
    @manuscript = @line.work.manuscripts.find(params[:manuscript_id])
    @manuscript_lines = @line.lines_in(@manuscript)
    @readings = @line.readings.where(manuscript: @manuscript).by_position.to_a
    @reading = @readings.find { |reading| reading.id.to_s == params[:reading] }
    if @manuscript_lines.empty? && !(@reading && helpers.dzi_path(@reading))
      @reading = @readings.find { |reading| helpers.dzi_path(reading) }
    end
  end

  private

  def back_fallback = verse_in_its_chapter(@line)
end
