class ApplicationController < ActionController::Base
  helper_method :back_fallback

  private

  # Label and address of the back button if the tab has no previous page. Nil on the start page.
  # A controller whose pages belong to a place of their own overrides it.
  def back_fallback
    return if helpers.current_page?(root_path) || helpers.current_page?(works_path)

    work = @work || (@line || @reading&.line)&.work
    if work&.persisted? && !helpers.current_page?(work_lines_path(work))
      [ work.name, work_lines_path(work, chapter: 1) ]
    else
      [ "Works", root_path ]
    end
  end
end
