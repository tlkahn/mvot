module ApplicationHelper
  def markdown(text)
    return "" if text.blank?
    Commonmarker.to_html(text, options: {
      extension: { footnotes: true, description_lists: true, table: true, subscript: true },
      render: {}
    }).html_safe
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
end
