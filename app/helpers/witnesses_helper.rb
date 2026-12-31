module WitnessesHelper
  def verse_name(line) = line.locus.presence || line.anchor_range || "line without a number"

  # For the element of the manuscript viewer: the pages that hold the verse, each with the outlines of its lines, or the
  # old image of a reading with its spot. Nil if there is no image.
  def verse_image_data(lines, reading, page_number)
    if lines.any?
      pages = lines.group_by(&:page).map { |page, on_page| page_data(page, on_page) }
      spot = reading.pdf_link["page"] if reading && reading.pdf_link.is_a?(Hash)
      spot += 1 if spot.is_a?(Integer) # the links count the pages from 0
      start = [ page_number, spot ].filter_map { |number| pages.index { |page| page[:number].to_s == number.to_s } }.first
      { manuscript_viewer_pages_value: pages, manuscript_viewer_start_value: start.to_i }
    elsif reading
      x, y = pdf_to_image_coordinates(reading.pdf_link)
      { manuscript_viewer_dzi_path_value: dzi_path(reading), manuscript_viewer_marker_x_value: x, manuscript_viewer_marker_y_value: y }.compact
    end
  end

  # What a line of a manuscript reads, and who says so
  def manuscript_line_reading(line)
    return [ line.editor_reading, "Checked by the editor" ] if line.checked
    return [ line.editor_reading, "Corrected by the editor, not checked" ] if line.editor_reading

    line.machine_reading.present? ? [ line.machine_reading, "Machine draft" ] : [ nil, "Not read" ]
  end

  private

  def page_data(page, lines)
    { number: page.number, url: manuscript_image_path(page.image), rotation: page.rotation, outlines: lines.map(&:outline),
      previous: page_link(page.previous_with_verse), next: page_link(page.next_with_verse) }
  end

  def page_link(page)
    { number: page.number, url: line_witness_path(page.first_verse, page.manuscript_id, page: page.number) } if page
  end
end
