# Value object representing a group of readings that share the same lemma/reading combination.
# This represents a single "variant" in the critical apparatus - multiple manuscripts
# may attest to the same variant reading for a given lemma.
#
# Example: If manuscripts N1, N2, and K all have "विद्याया" for lemma "विद्या",
# they form one ReadingVariant with 3 witnesses.
class ReadingVariant
  attr_reader :lemma_text, :reading_text, :readings, :line

  def initialize(lemma_text:, reading_text:, readings:, line: nil)
    @lemma_text = lemma_text
    @reading_text = reading_text
    @readings = readings
    @line = line || readings.first&.line
  end

  # Group readings by [lemma_text, reading_text] and return ReadingVariant objects
  def self.group_readings(readings, line: nil)
    readings.group_by { |r| [ r.lemma_text, r.reading_text ] }.map do |(lemma, reading), grouped|
      new(
        lemma_text: lemma,
        reading_text: reading,
        readings: grouped,
        line: line
      )
    end
  end

  # Unique key for this variant (used for adoption tracking)
  def key
    [ lemma_text, reading_text ]
  end

  # First reading in the group (for accessing shared attributes like certainty)
  def first_reading
    readings.first
  end

  # All manuscript sigla for this variant
  def sigla
    readings.map(&:siglum)
  end

  # All reading IDs
  def reading_ids
    readings.map(&:id)
  end

  # Combined certainty symbol (uses first reading's certainty)
  def certainty_symbol
    first_reading&.certainty_symbol
  end

  # Combined editorial notes from all readings
  def editorial_notes
    readings.map(&:editorial_notes).compact_blank.join("\n\n---\n\n")
  end

  # Check if this variant is marked as adopted by the editor
  def adopted?
    return false unless line
    line.variant_adopted?(lemma_text, reading_text)
  end

  # Number of manuscript witnesses for this variant
  def witness_count
    readings.size
  end

  # Comparison for sorting (by lemma position, then reading text)
  def <=>(other)
    [ lemma_occurrence || 0, lemma_text, reading_text ] <=>
      [ other.lemma_occurrence || 0, other.lemma_text, other.reading_text ]
  end

  # Lemma occurrence (position in line) - uses first reading's value
  def lemma_occurrence
    first_reading&.lemma_occurrence
  end

  def ==(other)
    other.is_a?(ReadingVariant) && key == other.key
  end

  def eql?(other)
    self == other
  end

  def hash
    key.hash
  end
end
