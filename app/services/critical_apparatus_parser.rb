class CriticalApparatusParser
  # Parse markdown critical apparatus into structured JSON
  # Expects format:
  # ## MVT 1.1cd
  # ### Lemma
  # - **Devanāgarī:** ...
  # - **IAST:** ...
  # - **Translation:** ...
  # ### Variants
  # | Source | Devanāgarī | IAST | Translation |
  # ...
  # ### Notes
  # 1. ...
  # ### Cross-references
  # - ...

  def self.parse(markdown_text)
    new(markdown_text).parse
  end

  def initialize(markdown_text)
    @text = markdown_text.to_s.strip
    @result = {}
  end

  def parse
    return {} if @text.blank?

    lines = @text.lines.map(&:rstrip)
    @result = {
      "verse_id" => extract_verse_id(lines),
      "lemma" => extract_lemma(lines),
      "variants" => extract_variants(lines),
      "notes" => extract_notes(lines),
      "cross_references" => extract_cross_references(lines)
    }

    @result.compact
  end

  private

  def extract_verse_id(lines)
    heading = lines.find { |l| l.match?(/^##\s+/) }
    return nil unless heading

    heading.sub(/^##\s+/, "").strip
  end

  def extract_lemma(lines)
    lemma_start = lines.index { |l| l.match?(/^###\s+Lemma/i) }
    return {} unless lemma_start

    lemma_end = lines[(lemma_start + 1)..].index { |l| l.match?(/^###/) }
    lemma_lines = if lemma_end
      lines[(lemma_start + 1)...(lemma_start + 1 + lemma_end)]
    else
      lines[(lemma_start + 1)..]
    end

    lemma = {}
    lemma_lines.each do |line|
      if (match = line.match(/^\s*-\s+\*\*Devan.+?:\*\*\s*(.+)/))
        lemma["devanagari"] = match[1].strip
      elsif (match = line.match(/^\s*-\s+\*\*IAST:\*\*\s*(.+)/))
        lemma["iast"] = match[1].strip
      elsif (match = line.match(/^\s*-\s+\*\*Translation:\*\*\s*(.+)/))
        lemma["translation"] = match[1].strip.gsub(/^[""]|[""]$/, "")
      end
    end

    lemma.empty? ? nil : lemma
  end

  def extract_variants(lines)
    variants_start = lines.index { |l| l.match?(/^###\s+Variants/i) }
    return [] unless variants_start

    variants_end = lines[(variants_start + 1)..].index { |l| l.match?(/^###/) }
    variants_lines = if variants_end
      lines[(variants_start + 1)...(variants_start + 1 + variants_end)]
    else
      lines[(variants_start + 1)..]
    end

    # Find table rows (skip header and separator)
    table_rows = variants_lines.select { |l| l.start_with?("|") && !l.include?("---") }
    return [] if table_rows.size <= 1 # Just header

    header = table_rows.first
    headers = header.split("|").map(&:strip).reject(&:blank?)

    variants = []
    table_rows[1..].each do |row|
      cells = row.split("|").map(&:strip).reject(&:blank?)
      next if cells.empty?

      variant = {
        "source" => {
          "label" => cells[0]
        },
        "reading" => {
          "devanagari" => cells[1] || ""
        }
      }

      variant["reading"]["iast"] = cells[2] if cells[2].present?
      variant["reading"]["translation"] = cells[3].gsub(/^[""]|[""]$/, "") if cells[3].present?

      variants << variant
    end

    variants
  end

  def extract_notes(lines)
    notes_start = lines.index { |l| l.match?(/^###\s+Notes/i) }
    return [] unless notes_start

    notes_end = lines[(notes_start + 1)..].index { |l| l.match?(/^###/) }
    notes_lines = if notes_end
      lines[(notes_start + 1)...(notes_start + 1 + notes_end)]
    else
      lines[(notes_start + 1)..]
    end

    notes = []
    note_counter = 1

    notes_lines.each do |line|
      if (match = line.match(/^\s*\d+\.\s+(.+)/))
        notes << {
          "id" => "N#{note_counter}",
          "text" => match[1].strip
        }
        note_counter += 1
      end
    end

    notes
  end

  def extract_cross_references(lines)
    xref_start = lines.index { |l| l.match?(/^###\s+Cross-references/i) }
    return [] unless xref_start

    xref_lines = lines[(xref_start + 1)..]

    cross_refs = []
    xref_lines.each do |line|
      # Format: - Work, *Title* Locus — Note
      if (match = line.match(/^\s*-\s+(.+?)[\s,]+\*(.+?)\*\s+(\S+)(?:\s+—\s+(.+))?/))
        author = match[1].strip
        work = match[2].strip
        locus = match[3].strip
        note = match[4]&.strip

        cross_refs << {
          "work" => "#{author}, #{work}",
          "locus" => locus
        }.tap { |ref| ref["note"] = note if note.present? }
      elsif (match = line.match(/^\s*-\s+\*(.+?)\*\s+(\S+)(?:\s+—\s+(.+))?/))
        # Format: - *Title* Locus — Note
        work = match[1].strip
        locus = match[2].strip
        note = match[3]&.strip

        cross_refs << {
          "work" => work,
          "locus" => locus
        }.tap { |ref| ref["note"] = note if note.present? }
      end
    end

    cross_refs
  end
end
