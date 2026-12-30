require "test_helper"

class WitnessTextTest < ActiveSupport::TestCase
  include WitnessData

  setup { @b28 = manuscript("B28") }

  test "a lemma is replaced by the reading, which is marked and names the words of the edition" do
    line = verse("VBT 1.2")
    record line, @b28, { "saṃśayaḥ" => "saṃśayā" }
    record line, manuscript("C4245"), { "nivṛtto" => "nivṛttaṃ" }

    assert_equal "adyāpi na nivṛtto me [saṃśayā|saṃśayaḥ] parameśvara / kiṃrūpaṃ tattvato deva śabdarāśikalāmayam", text(line)
  end

  test "all places are found in the text of the edition, not in the readings before them" do
    line = verse("VBT 1.9", "tad asāratayā devi vijñeyaṃ śakrajālavat")
    record line, @b28, { "śakra" => "indra", "devi" => "śakra devi" }

    assert_equal "tad asāratayā [śakra devi|devi] vijñeyaṃ [indra|śakra]jālavat", text(line)
  end

  test "the verse has the lines of the edition, but a reading over the end of a line keeps them together" do
    line = verse("VBT 1.2")
    record line, @b28, { "saṃśayaḥ" => "saṃśayā", "deva" => "devi" }
    assert_equal [ "adyāpi na nivṛtto me [saṃśayā|saṃśayaḥ] parameśvara", "kiṃrūpaṃ tattvato [devi|deva] śabdarāśikalāmayam" ], lines_of(line)

    record line, manuscript("C4245"), { "parameśvara / kiṃrūpaṃ" => "parameśvari kiṃ rūpaṃ" }
    assert_equal [ "adyāpi na nivṛtto me saṃśayaḥ [parameśvari kiṃ rūpaṃ|parameśvara / kiṃrūpaṃ] tattvato deva śabdarāśikalāmayam" ],
                 lines_of(line, line.work.manuscripts.last)
  end

  test "a lemma that occurs twice has a place only if the reading says which one is meant" do
    line = verse("VBT 1.3")
    reading, = record line, @b28, { "kiṃ vā" => "kiṃ" }
    assert_equal line.iast, text(line)
    assert_equal [ reading ], line.text_of_witness(@b28).unplaced

    { 0 => /\A\[kiṃ\|kiṃ vā\] navātma/, 1 => /bhinnaṃ vā \[kiṃ\|kiṃ vā\] śakti/, 2 => /\A[^|]+\z/ }.each do |occurrence, expected|
      reading.update!(lemma_occurrence: occurrence)
      assert_match expected, text(line)
      assert_equal occurrence == 2, line.text_of_witness(@b28).unplaced.any?
    end
  end

  test "the words of a lemma may be separated differently in the verse" do
    line = verse("VBT 1.18", "śaktiśaktimator  yadvad abhedaḥ")
    record line, @b28, { "śaktimator yadvad" => "śaktimato yasmād" }

    assert_equal "śakti[śaktimato yasmād|śaktimator  yadvad] abhedaḥ", text(line)
  end

  test "of two lemmas that overlap, the first one in the verse is placed, and the other one is not lost" do
    line = verse("VBT 1.3")
    second, = record line, @b28, { "vā kiṃ vā śakti" => "vā śakti" }
    record line, @b28, { "bhedabhinnaṃ vā kiṃ" => "bhedabhinnātmā kiṃ vā" }

    assert_equal "kiṃ vā navātmabhedena bhairave bhairavākṛtau / triśiro[bhedabhinnātmā kiṃ vā|bhedabhinnaṃ vā kiṃ] vā śaktitrayātmakam", text(line)
    assert_equal [ second ], line.text_of_witness(@b28).unplaced
  end

  test "the text is the first writing, and the correction is named, in any order" do
    [ %w[primary corrected], %w[corrected primary] ].each_with_index do |types, i|
      line = verse("VBT 1.18")
      written = { "primary" => "śaktimato yasmād", "corrected" => "śaktimator yasmād" }
      types.each { |type| record line, @b28, { "śaktimator yadvad" => written[type] }, witness_type: type }

      assert_equal "śakti[śaktimato yasmād|śaktimator yadvad] abhedaḥ sarvadā sthitaḥ / atas taddharmadharmitvāt parā śaktiḥ parātmanaḥ", text(line), types
      piece = line.text_of_witness(@b28).pieces.find(&:edition)
      assert_equal [ "śaktimator yasmād" ], piece.later.map(&:reading_text)
      assert_empty line.text_of_witness(@b28).unplaced
    end
  end

  test "if only a correction is recorded, the words of the edition stay and are marked" do
    line = verse("VBT 1.31", "tayāpūryāśu mūrdhāntaṃ")
    correction, = record line, @b28, { "tayā" => "tathā" }, witness_type: "corrected"

    assert_equal "[tayā|tayā]pūryāśu mūrdhāntaṃ", text(line)
    assert_equal [ correction ], line.text_of_witness(@b28).pieces.first.later
  end

  test "adopted readings do not enter the text of a manuscript" do
    line = verse("VBT 1.18")
    record line, manuscript("S7716"), { "sarvadā" => "sarvathā" }
    line.adopt_variant!("sarvadā", "sarvathā")
    record line, @b28, { "śaktimator yadvad" => "śaktimato yasmād" }

    assert_includes text(line), "[śaktimato yasmād|śaktimator yadvad] abhedaḥ sarvadā sthitaḥ"
  end

  test "a verse in a gap is missing, and other gaps are named" do
    lines = [ "VBT 1.13", "VBT 1.14", "VBT 1.15", "VBT 1.16" ].map { |locus| verse(locus, "a / b") }
    gap("1.14c", "1.15d")
    gap("1.13a", nil, stale: true)

    assert_equal [ [ false, [] ], [ false, [ "1.14c-1.15d" ] ], [ true, [ "1.14c-1.15d" ] ], [ false, [] ] ],
                 lines.map { |line| line.text_of_witness(@b28).then { |text| [ text.missing?, text.gaps.map(&:description) ] } }
  end

  test "a verse in a gap that has a reading is not called missing" do
    line = verse("VBT 1.2")
    record line, @b28, { "saṃśayaḥ" => "saṃśayā" }
    gap("1.1a", "1.4b")

    assert_not line.text_of_witness(@b28).missing?
    assert_equal 1, line.text_of_witness(@b28).gaps.size
  end

  test "a line without a number is missing if the verses around it are missing in one gap" do
    lines = [ "VBT 1.4", nil, "VBT 1.5", nil, "VBT 1.6", nil ].map { |locus| verse(locus, "a / b") }
    gap("1.4a", "1.5d")

    assert_equal [ true, true, true, false, false, false ], lines.map { |line| line.text_of_witness(@b28).missing? }
  end

  test "the first writing says how certain it is" do
    line = verse("VBT 1.31", "tayāpūryāśu mūrdhāntaṃ")
    reading, = record line, @b28, { "tayā" => "tathā" }

    { "certain" => "", "probable" => "(?)", "uncertain" => "(?!)", "illegible" => "†" }.each do |certainty, symbol|
      reading.update!(certainty: certainty)
      assert_equal [ symbol, "" ], line.reload.text_of_witness(@b28).pieces.map { |piece| piece.certainty_symbol.to_s }, certainty
    end
  end

  test "an uncertain correction does not make the words of the edition uncertain" do
    line = verse("VBT 1.31", "tayāpūryāśu mūrdhāntaṃ")
    record line, @b28, { "tayā" => "tathā" }, witness_type: "corrected", certainty: "uncertain"

    assert_equal "tayā", line.text_of_witness(@b28).pieces.first.text
    assert_empty line.text_of_witness(@b28).pieces.first.certainty_symbol.to_s
  end

  test "a gap in one half of a split verse belongs to the line with this half" do
    first, second, following = { "VBT 1.7ab" => "a .", "VBT 1.7" => "b .", "VBT 1.8" => "a / b" }.map { |locus, iast| verse(locus, iast) }

    { %w[1.7c 1.7d] => %i[none missing none], %w[1.7a 1.7b] => %i[missing none none], %w[1.7c 1.8d] => %i[none missing missing],
      %w[1.6a 1.7b] => %i[missing none none], %w[1.7b 1.7c] => %i[gap gap none] }.each do |(from, to), expected|
      Lacuna.where(manuscript: @b28).delete_all
      gap(from, to)
      found = [ first, second, following ].map { |line| line.text_of_witness(@b28).then { |text| text.missing? ? :missing : text.gaps.any? ? :gap : :none } }
      assert_equal expected, found, "#{from} to #{to}"
    end
  end

  private

  def gap(first, last, stale: false)
    lines(:one).then { |line| Lacuna.create!(line: line, manuscript: @b28, start_locus: first, end_locus: last, stale: stale, raw_note: first, note_fingerprint: first, last_synced_at: Time.current) }
    @b28.reload
  end

  # The verse, with [reading|words of the edition] where the manuscript differs
  def text(line, manuscript = @b28) = joined(line.reload.text_of_witness(manuscript).pieces)
  def lines_of(line, manuscript = @b28) = line.reload.text_of_witness(manuscript).lines.map { |pieces| joined(pieces) }
  def joined(pieces) = pieces.map { |piece| piece.edition ? "[#{piece.text}|#{piece.edition}]" : piece.text }.join
end
