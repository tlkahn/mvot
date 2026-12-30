# The manuscript whose text a page shows instead of the edition: ?witness=B28
module WitnessChoice
  extend ActiveSupport::Concern

  included { helper_method :witness_choice }

  private

  def choose_witness(work)
    @witnesses = work.witnesses
    @witness = @witnesses.find { |manuscript| manuscript.siglum == params[:witness] }
  end

  # For links to pages that keep the choice
  def witness_choice = { witness: @witness&.siglum }

  # Label and address of the back button for a page of one verse: the verse in its chapter
  def verse_in_its_chapter(line)
    [ line.work.name, work_lines_path(line.work, chapter: line.chapter, anchor: "line-#{line.id}", **witness_choice) ]
  end
end
