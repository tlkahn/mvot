module LinesHelper
  LATER_READINGS = { "corrected" => "Corrected", "marginal" => "In the margin", "interlinear" => "Between the lines" }.freeze

  # A part of WitnessText. A word of the manuscript is marked, and names the words of the edition and later corrections.
  # The id is unique on the page.
  def witness_piece(piece, id:)
    return piece.text unless piece.edition

    notes = [ "Edition: #{piece.edition}" ] + piece.later.map do |reading|
      "#{LATER_READINGS.fetch(reading.witness_type)}: #{reading.reading_text}#{reading.certainty_symbol}"
    end
    tip = tag.span(safe_join(notes.map { |note| tag.span(note) }), id: id, class: "witness-tip", role: "tooltip", hidden: true, data: { witness_word_target: "tip" })
    certainty = tag.sup(piece.certainty_symbol) if piece.certainty_symbol.present?
    tag.mark(safe_join([ piece.text, certainty, tip ].compact), class: "witness-word", tabindex: 0, aria: { describedby: id },
             data: { controller: "witness-word", action: "pointerenter->witness-word#enter pointerleave->witness-word#leave focus->witness-word#show blur->witness-word#hide keydown.esc@document->witness-word#hide" })
  end

  def witness_lines(text, id:)
    lines = text.lines.map.with_index do |pieces, line|
      tag.span(safe_join(pieces.map.with_index { |piece, i| witness_piece(piece, id: "#{id}-#{line}-#{i}") }), class: "verse-line")
    end
    safe_join(lines)
  end

  # The number of the verse without the short name of the work
  def verse_number(line) = line.locus.gsub(/[[:alpha:]]+ ?(?=[\d०-९])/, "")

  # The lines of a verse in each script
  def verse_lines(texts)
    Line::SCRIPT_FIELDS.keys.index_with { |script| VerseLines.of(texts[script], script.to_s) }
  end

  def texts_of(line) = { devanagari: line.raw_line, iast: iast_with_adopted_variants(line), sharada: line.sharada }

  # verse_script.js shows it in the other scripts
  def verse_paragraph(texts, **options)
    lines = verse_lines(texts)
    tag.p(safe_join(lines[:devanagari].map { |text| tag.span(text, class: "verse-line") }), data: { lines: lines, **options.delete(:data).to_h }, **options)
  end

  # A reading of WitnessText that has no clear place in the verse
  def unplaced_reading(reading)
    later = LATER_READINGS[reading.witness_type]
    "#{reading.lemma_text} → #{reading.reading_text}#{reading.certainty_symbol}#{" (#{later.downcase_first})" if later}"
  end

  # The note on a word: the word, the passages to compare, and the text
  def word_note_html(item, line)
    return "" if item.notes.blank?

    note = item.note
    heading = tag.p(safe_join([ tag.strong(note.word), ("cf. #{note.testimonia}" if note.testimonia.present?) ].compact, " "))
    safe_join([ heading, note_html(note.text, line) ])
  end

  # Render critical apparatus as HTML
  # Uses the CriticalApparatusRenderer to convert structured data to HTML
  def render_critical_apparatus(line)
    return "" if line.critical_apparatus_data.blank? || line.critical_apparatus_data == {}

    html = CriticalApparatusRenderer.to_html(line.critical_apparatus_data)
    sanitize(html, tags: %w[div h3 h4 p table thead tbody tr th td ul ol li em sup a span], attributes: %w[class id href data-controller data-action data-variant-toggle-target data-variant-toggle-text-value data-loaded])
  end

  # Render critical apparatus from markdown
  # Parses markdown and renders as HTML
  def render_critical_apparatus_from_markdown(line)
    return "" if line.critical_apparatus.blank?

    begin
      parsed_data = CriticalApparatusParser.parse(line.critical_apparatus)
      html = CriticalApparatusRenderer.to_html(parsed_data)
      sanitize(html, tags: %w[div h3 h4 p table thead tbody tr th td ul ol li em sup a span], attributes: %w[class id href data-controller data-action data-variant-toggle-target data-variant-toggle-text-value data-loaded])
    rescue StandardError => e
      content_tag(:div, "Error rendering apparatus: #{e.message}", class: "alert alert-danger")
    end
  end

  # Get apparatus data (either from JSONB or parse markdown)
  def apparatus_data_for(line)
    if line.critical_apparatus_data.present? && line.critical_apparatus_data != {}
      line.critical_apparatus_data
    elsif line.critical_apparatus.present?
      CriticalApparatusParser.parse(line.critical_apparatus)
    else
      {}
    end
  end

  # Apply adopted variant replacements to IAST text
  # Returns the IAST with lemma texts replaced by their adopted reading texts
  # Delegates to Line#text_with_adopted_variants
  def iast_with_adopted_variants(line)
    line.text_with_adopted_variants(:iast) || line.iast
  end
end
