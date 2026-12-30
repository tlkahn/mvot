# A verse as one manuscript reads it. mvot records only where a manuscript differs from the edition, so the other
# words are those of the edition, and nothing is known about them.
class WitnessText
  # A part of the verse. Where the manuscript differs, edition has the words of the edition, and later has the
  # readings that are not by the first hand: corrections, and notes in the margin or between the lines.
  Piece = Data.define(:text, :edition, :later, :certainty_symbol)

  attr_reader :unplaced

  def initialize(line, manuscript)
    @line = line
    @text = line.iast.to_s
    @readings = line.readings.select { |reading| reading.manuscript_id == manuscript.id }.sort_by(&:id)
    @gaps = manuscript.lacunae.reject(&:stale)
    @placed = {}
    @unplaced = []
    @readings.partition(&:primary?).each { |readings| place(readings) }
  end

  def recorded? = @readings.any?

  # Whether the whole verse is lost in the manuscript. A recorded reading says that it is not.
  def missing? = !recorded? && @gaps.any? { |gap| covered_by?(gap) }

  # The gaps of the manuscript in this verse
  def gaps = @gaps.select { |gap| @line.padas && gap.touches?(*@line.padas) }

  # The pieces of each line. A reading that goes over the end of a line keeps it together with the next one.
  def lines
    VerseLines.ranges(@text).slice_when { |line, following| @placed.keys.none? { |range| range.begin < following.begin && line.end < range.end } }
              .map { |lines| pieces(lines.first.begin...lines.last.end) }
  end

  def pieces(within = 0...@text.length)
    position = within.begin
    parts = @placed.select { |range, _| within.cover?(range.begin) }.sort_by { |range, _| range.begin }.flat_map do |range, readings|
      before = plain(position...range.begin)
      position = range.end
      first, later = readings.partition(&:primary?)
      edition = @text[range]
      [ before, Piece.new(text: first.first&.reading_text || edition, edition: edition, later: later, certainty_symbol: first.first&.certainty_symbol) ]
    end
    [ *parts, plain(position...within.end) ].reject { |piece| piece.text.empty? }
  end

  private

  # A line without a number, such as "bhairava uvāca", is lost if the verses around it are
  def covered_by?(gap)
    return gap.covers?(*@line.padas) if @line.padas
    return false if @line.locus.present? || !gap.range?

    [ @line.previous_line, @line.next_line ].all? { |neighbour| neighbour&.padas && gap.covers?(*neighbour.padas) }
  end

  def plain(range) = Piece.new(text: @text[range], edition: nil, later: [], certainty_symbol: nil)

  def place(readings)
    places = readings.index_with { |reading| place_of(reading) }
    @unplaced += readings.reject { |reading| places[reading] }
    places.compact.sort_by { |_, range| [ range.begin, -range.size ] }.each do |reading, range|
      if @placed.key?(range) && !reading.primary?
        @placed[range] << reading
      elsif @placed.keys.none? { |other| other.begin < range.end && range.begin < other.end }
        @placed[range] = [ reading ]
      else
        @unplaced << reading
      end
    end
  end

  # A lemma that occurs more than once has a place only if the reading says which one is meant
  def place_of(reading)
    places = @text.enum_for(:scan, Line.pattern_of(reading.lemma_text)).map { Regexp.last_match.begin(0)...Regexp.last_match.end(0) }
    reading.lemma_occurrence ? places[reading.lemma_occurrence] : (places.first if places.one?)
  end
end
