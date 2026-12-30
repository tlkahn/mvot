# A verse as one manuscript reads it. mvot records only where a manuscript differs from the edition, so the other
# words are those of the edition, and nothing is known about them.
class WitnessText
  # A part of the verse. Where the manuscript differs, edition has the words of the edition, and later has the
  # readings that are not by the first hand: corrections, and notes in the margin or between the lines.
  Piece = Data.define(:text, :edition, :later)

  attr_reader :unplaced

  def initialize(line, manuscript)
    @text = line.iast.to_s
    @readings = line.readings.select { |reading| reading.manuscript_id == manuscript.id }.sort_by(&:id)
    @placed = {}
    @unplaced = []
    @readings.partition(&:primary?).each { |readings| place(readings) }
  end

  def pieces
    position = 0
    parts = @placed.sort_by { |range, _| range.begin }.flat_map do |range, readings|
      before = plain(position...range.begin)
      position = range.end
      first, later = readings.partition(&:primary?)
      edition = @text[range]
      [ before, Piece.new(text: first.first&.reading_text || edition, edition: edition, later: later) ]
    end
    [ *parts, plain(position..) ].reject { |piece| piece.text.empty? }
  end

  private

  def plain(range) = Piece.new(text: @text[range], edition: nil, later: [])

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
