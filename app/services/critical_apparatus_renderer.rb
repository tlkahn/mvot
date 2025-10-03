require "commonmarker"

class CriticalApparatusRenderer
  # Render structured critical apparatus data to various formats

  def self.to_html(apparatus_data, options = {})
    new(apparatus_data, options).to_html
  end

  def self.to_markdown(apparatus_data, options = {})
    new(apparatus_data, options).to_markdown
  end

  def initialize(apparatus_data, options = {})
    @data = apparatus_data.deep_stringify_keys
    @options = options
  end

  def to_html
    return "" if @data.blank?

    html = []

    # Main apparatus container
    html << %(<div class="critical-apparatus">)

    # Verse heading
    if @data["verse_id"].present?
      html << %(  <h3 class="apparatus-verse-id">#{escape_html(@data["verse_id"])}</h3>)
    end

    # Lemma section
    if @data["lemma"].present?
      html << render_lemma_html(@data["lemma"])
    end

    # Variants table
    if @data["variants"].present? && @data["variants"].any?
      html << render_variants_html(@data["variants"])
    end

    # Notes (as footnotes)
    if @data["notes"].present? && @data["notes"].any?
      html << render_notes_html(@data["notes"])
    end

    # Cross-references
    if @data["cross_references"].present? && @data["cross_references"].any?
      html << render_cross_references_html(@data["cross_references"])
    end

    html << %(</div>)

    html.join("\n")
  end

  def to_markdown
    return "" if @data.blank?

    md = []

    # Verse heading
    level = @data.dig("rendering", "markdown_heading_level") || 2
    heading_prefix = "#" * level
    md << "#{heading_prefix} #{@data['verse_id']}" if @data["verse_id"].present?
    md << ""

    # Lemma
    if @data["lemma"].present?
      md << "### Lemma"
      lemma = @data["lemma"]
      md << "- **Devanāgarī:** #{lemma['devanagari']}" if lemma["devanagari"].present?
      md << "- **IAST:** #{lemma['iast']}" if lemma["iast"].present?
      md << "- **Translation:** \"#{lemma['translation']}\"" if lemma["translation"].present?
      md << ""
    end

    # Variants
    if @data["variants"].present? && @data["variants"].any?
      md << "### Variants"
      md << render_variants_markdown(@data["variants"])
      md << ""
    end

    # Notes
    if @data["notes"].present? && @data["notes"].any?
      md << "### Notes"
      @data["notes"].each_with_index do |note, idx|
        md << "#{idx + 1}. #{note['text']}"
      end
      md << ""
    end

    # Cross-references
    if @data["cross_references"].present? && @data["cross_references"].any?
      md << "### Cross-references"
      @data["cross_references"].each do |xref|
        line = "- *#{xref['work']}* #{xref['locus']}"
        line += " — #{xref['note']}" if xref["note"].present?
        md << line
      end
      md << ""
    end

    md.join("\n")
  end

  private

  def render_lemma_html(lemma)
    html = []
    html << %(  <div class="apparatus-lemma">)
    html << %(    <h4>Lemma</h4>)

    if lemma["devanagari"].present?
      html << %(    <p class="devanagari">#{escape_html(lemma["devanagari"])}</p>)
    end

    if lemma["iast"].present?
      html << %(    <p class="iast"><em>#{escape_html(lemma["iast"])}</em></p>)
    end

    if lemma["translation"].present?
      html << %(    <p class="translation">"#{escape_html(lemma["translation"])}"</p>)
    end

    html << %(  </div>)
    html.join("\n")
  end

  def render_variants_html(variants)
    html = []
    html << %(  <div class="apparatus-variants">)
    html << %(    <h4>Variants</h4>)
    html << %(    <table class="variants-table">)
    html << %(      <thead>)
    html << %(        <tr>)
    html << %(          <th>Source</th>)
    html << %(          <th>Devanāgarī</th>)
    html << %(          <th>IAST</th>)
    html << %(          <th>Translation</th>)
    html << %(        </tr>)
    html << %(      </thead>)
    html << %(      <tbody>)

    variants.each_with_index do |variant, idx|
      source = variant.dig("source", "label") || ""
      reading = variant["reading"] || {}
      devanagari_text = reading["devanagari"] || ""
      devanagari_escaped = escape_html(devanagari_text)

      html << %(        <tr data-controller="variant-toggle" data-variant-toggle-text-value="#{devanagari_escaped}">)
      html << %(          <td>#{escape_html(source)}</td>)
      html << %(          <td class="devanagari" data-variant-toggle-target="original" data-action="click->variant-toggle#toggle">#{devanagari_escaped}</td>)
      html << %(          <td class="devanagari-decomp hidden" data-variant-toggle-target="decomp" data-action="click->variant-toggle#toggle" data-loaded="false">)
      html << %(            <span class="decomp-placeholder">Loading...</span>)
      html << %(          </td>)
      html << %(          <td class="iast"><em>#{escape_html(reading["iast"] || "")}</em></td>)
      html << %(          <td class="translation">#{escape_html(reading["translation"] || "")}</td>)
      html << %(        </tr>)

      # Add note references if present
      if variant["note_ids"].present?
        note_refs = variant["note_ids"].map { |id| %(<sup><a href="##{id}">#{id.sub('N', '')}</a></sup>) }.join(", ")
        html[-1] = html[-1].sub("</td>\n        </tr>", " #{note_refs}</td>\n        </tr>")
      end
    end

    html << %(      </tbody>)
    html << %(    </table>)
    html << %(  </div>)
    html.join("\n")
  end

  def render_variants_markdown(variants)
    return "" if variants.empty?

    md = []
    md << "| Source | Devanāgarī | IAST | Translation |"
    md << "|--------|------------|------|-------------|"

    variants.each do |variant|
      source = variant.dig("source", "label") || ""
      reading = variant["reading"] || {}

      row = [
        source,
        reading["devanagari"] || "",
        reading["iast"] || "",
        reading["translation"] || ""
      ].map { |cell| cell.to_s.gsub("|", "\\|") } # Escape pipes

      md << "| #{row.join(' | ')} |"
    end

    md.join("\n")
  end

  def render_notes_html(notes)
    html = []
    html << %(  <div class="apparatus-notes">)
    html << %(    <h4>Notes</h4>)
    html << %(    <ol>)

    notes.each do |note|
      id = note["id"] || ""
      text = note["text"] || ""
      # Convert markdown in note text to HTML
      text_html = Commonmarker.to_html(text, options: { parse: { smart: true } })
      html << %(      <li id="#{escape_html(id)}">#{text_html.strip}</li>)
    end

    html << %(    </ol>)
    html << %(  </div>)
    html.join("\n")
  end

  def render_cross_references_html(cross_refs)
    html = []
    html << %(  <div class="apparatus-cross-refs">)
    html << %(    <h4>Cross-references</h4>)
    html << %(    <ul>)

    cross_refs.each do |xref|
      work = xref["work"] || ""
      locus = xref["locus"] || ""
      note = xref["note"]

      text = "<em>#{escape_html(work)}</em> #{escape_html(locus)}"
      text += " — #{escape_html(note)}" if note.present?

      html << %(      <li>#{text}</li>)
    end

    html << %(    </ul>)
    html << %(  </div>)
    html.join("\n")
  end

  def escape_html(text)
    return "" if text.nil?

    text.to_s
        .gsub("&", "&amp;")
        .gsub("<", "&lt;")
        .gsub(">", "&gt;")
        .gsub('"', "&quot;")
        .gsub("'", "&#39;")
  end
end
