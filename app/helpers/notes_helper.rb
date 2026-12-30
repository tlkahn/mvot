# Notes are Markdown. They name manuscripts with tags such as {ms:B28}
module NotesHelper
  MANUSCRIPT_TAG = /\{ms:\s*([^{}\s](?:[^{}]*[^{}\s])?)\s*\}/

  # A note on a verse as HTML. A tag becomes a link to the verse in that manuscript if there is an image of it, and
  # otherwise only the siglum. In code it stays as it is.
  def note_html(text, line)
    html = markdown(text)
    return html unless html.match?(MANUSCRIPT_TAG)

    note = Nokogiri::HTML5.fragment(html)
    note.xpath(".//text()[contains(., '{ms:') and not(ancestor::code)]").each do |node|
      in_link = node.ancestors("a").any? # links cannot be nested
      parts = node.text.split(MANUSCRIPT_TAG, -1).map.with_index do |part, i| # text and sigla take turns
        i.odd? ? manuscript_tag(part, line, link: !in_link) : part
      end
      node.replace(safe_join(parts))
    end
    note.to_html.html_safe
  end

  private

  def manuscript_tag(siglum, line, link:)
    manuscripts, images = manuscripts_and_images(line.work_id)
    manuscript = manuscripts[siglum]
    if manuscript.nil?
      tag.span(siglum, class: "manuscript-tag manuscript-tag--unknown", title: "No manuscript of this work has the siglum #{siglum}")
    elsif images.exclude?([ line.id, manuscript.id ])
      tag.span(siglum, class: "manuscript-tag", title: "No image of #{verse_name(line)} in #{siglum}")
    elsif link
      link_to(siglum, line_witness_path(line, manuscript), title: "#{verse_name(line)} in #{siglum}", data: { turbo_frame: "manuscript-panel" })
    else
      siglum
    end
  end

  # The manuscripts of a work by siglum, and the pairs of verse and manuscript with an image: imported lines, or the old
  # image of a reading. Read once for all the notes of a page.
  def manuscripts_and_images(work_id)
    @manuscripts_and_images ||= {}
    @manuscripts_and_images[work_id] ||= begin
      verses = Line.where(work_id: work_id)
      imported = ManuscriptLinePlace.where(line: verses).joins(manuscript_line: :page).distinct.pluck(:line_id, "manuscript_pages.manuscript_id")
      old = Reading.with_pdf_link.where(line: verses).select { |reading| dzi_path(reading) }.pluck(:line_id, :manuscript_id)
      [ Manuscript.where(work_id: work_id).index_by(&:siglum), (imported + old).to_set ]
    end
  end
end
