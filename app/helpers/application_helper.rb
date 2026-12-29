module ApplicationHelper
  def markdown(text)
    return "" if text.blank?
    Commonmarker.to_html(text, options: {
      extension: { footnotes: true, description_lists: true, table: true, subscript: true },
      render: {}
    }).html_safe
  end

  # Label and address of the back button if the tab has no previous page. Nil on the start page.
  def back_fallback
    return if current_page?(root_path) || current_page?(works_path)

    work = @work || (@line || @reading&.line)&.work
    if work&.persisted? && !current_page?(work_lines_path(work))
      [ work.name, work_lines_path(work, chapter: 1) ]
    else
      [ "Works", root_path ]
    end
  end
end
