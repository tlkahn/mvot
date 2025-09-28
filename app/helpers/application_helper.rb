module ApplicationHelper
  def markdown(text)
    return "" if text.blank?
    Commonmarker.to_html(text, options: {
      extension: { footnotes: true, description_lists: true, table: true, subscript: true },
      render: {}
    }).html_safe
  end
end
