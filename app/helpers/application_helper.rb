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

  # svg icon helpers

  def edit_icon_svg
    <<~SVG.html_safe
      <svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.5">
        <path d="M11 2L14 5L5 14H2V11L11 2Z"/>
      </svg>
    SVG
  end

  def search_icon_svg
    <<~SVG.html_safe
      <svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.5">
        <circle cx="6.5" cy="6.5" r="4.5"/>
        <path d="M10 10L14 14"/>
      </svg>
    SVG
  end

  def pdf_icon_svg
    <<~SVG.html_safe
      <svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.5">
        <path d="M3 1H10L13 4V15H3V1Z"/>
        <path d="M10 1V4H13"/>
        <path d="M5 8H11M5 10.5H11M5 13H8"/>
      </svg>
    SVG
  end

  def image_icon_svg
    <<~SVG.html_safe
      <svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.5">
        <rect x="1" y="2" width="14" height="12" rx="1"/>
        <circle cx="5" cy="6" r="1.5"/>
        <path d="M1 11L5 7L8 10L11 7L15 11"/>
      </svg>
    SVG
  end
end
