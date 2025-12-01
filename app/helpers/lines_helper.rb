module LinesHelper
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

  # Check if line has any items with notes
  def line_has_notes?(line)
    line.originals.any? { |o| o.items.any? { |item| item.notes.present? } }
  end

  # Apply adopted variant replacements to IAST text
  # Returns the IAST with lemma texts replaced by their adopted reading texts
  def iast_with_adopted_variants(line)
    return line.iast if line.iast.blank? || line.adopted_variants.blank?

    text = line.iast
    line.adopted_variants.each do |lemma_text, reading_text|
      # Allow flexible whitespace matching between words in the lemma
      lemma_words = lemma_text.split(/\s+/)
      pattern = lemma_words.map { |w| Regexp.escape(w) }.join('\s*')
      text = text.sub(/#{pattern}/, reading_text)
    end
    text
  end
end
