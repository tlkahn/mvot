require "test_helper"

class LineTest < ActiveSupport::TestCase
  setup do
    @work = works(:one)
  end

  # Tests for commentary? method
  test "commentary? returns true for commentary locus with colon" do
    line = Line.new(locus: "VSpkC 1.1:2", raw_line: "test", work: @work)
    assert line.commentary?
  end

  test "commentary? returns false for root text locus without colon" do
    line = Line.new(locus: "VSpk 1.1", raw_line: "test", work: @work)
    assert_not line.commentary?
  end

  test "commentary? returns false for blank locus" do
    line = Line.new(locus: nil, raw_line: "test", work: @work)
    assert_not line.commentary?
  end

  # Tests for root_locus method
  test "root_locus extracts root text reference from commentary" do
    line = Line.new(locus: "VSpkC 1.1:2", raw_line: "test", work: @work)
    assert_equal "VSpk 1.1", line.root_locus
  end

  test "root_locus handles multi-digit commentary indices" do
    line = Line.new(locus: "VSpkC 1.1:15", raw_line: "test", work: @work)
    assert_equal "VSpk 1.1", line.root_locus
  end

  test "root_locus handles different work abbreviations" do
    line = Line.new(locus: "AbhTsC 5.2:3", raw_line: "test", work: @work)
    assert_equal "AbhTs 5.2", line.root_locus
  end

  test "root_locus returns nil for non-commentary" do
    line = Line.new(locus: "VSpk 1.1", raw_line: "test", work: @work)
    assert_nil line.root_locus
  end

  test "root_locus returns nil for blank locus" do
    line = Line.new(locus: nil, raw_line: "test", work: @work)
    assert_nil line.root_locus
  end

  # Tests for commentary_index method
  test "commentary_index extracts index from commentary locus" do
    line = Line.new(locus: "VSpkC 1.1:2", raw_line: "test", work: @work)
    assert_equal 2, line.commentary_index
  end

  test "commentary_index handles multi-digit indices" do
    line = Line.new(locus: "VSpkC 1.1:15", raw_line: "test", work: @work)
    assert_equal 15, line.commentary_index
  end

  test "commentary_index returns nil for non-commentary" do
    line = Line.new(locus: "VSpk 1.1", raw_line: "test", work: @work)
    assert_nil line.commentary_index
  end

  test "commentary_index returns nil for blank locus" do
    line = Line.new(locus: nil, raw_line: "test", work: @work)
    assert_nil line.commentary_index
  end

  # Tests for work_abbreviation method
  test "work_abbreviation extracts abbreviation from root text locus" do
    line = Line.new(locus: "VSpk 1.1", raw_line: "test", work: @work)
    assert_equal "VSpk", line.work_abbreviation
  end

  test "work_abbreviation extracts abbreviation from commentary locus" do
    line = Line.new(locus: "VSpkC 1.1:2", raw_line: "test", work: @work)
    assert_equal "VSpkC", line.work_abbreviation
  end

  test "work_abbreviation handles different abbreviations" do
    line = Line.new(locus: "AbhTs 5.2", raw_line: "test", work: @work)
    assert_equal "AbhTs", line.work_abbreviation
  end

  test "work_abbreviation returns nil for blank locus" do
    line = Line.new(locus: nil, raw_line: "test", work: @work)
    assert_nil line.work_abbreviation
  end

  # Tests for verse_reference method
  test "verse_reference extracts reference from root text locus" do
    line = Line.new(locus: "VSpk 1.1", raw_line: "test", work: @work)
    assert_equal "1.1", line.verse_reference
  end

  test "verse_reference extracts full reference from commentary locus" do
    line = Line.new(locus: "VSpkC 1.1:2", raw_line: "test", work: @work)
    assert_equal "1.1:2", line.verse_reference
  end

  test "verse_reference handles different formats" do
    line = Line.new(locus: "AbhTs 5.2", raw_line: "test", work: @work)
    assert_equal "5.2", line.verse_reference
  end

  test "verse_reference returns nil for blank locus" do
    line = Line.new(locus: nil, raw_line: "test", work: @work)
    assert_nil line.verse_reference
  end

  # Tests for chapter method with commentary support
  test "chapter extracts chapter from commentary locus" do
    line = Line.new(locus: "VSpkC 1.1:2", raw_line: "test", work: @work)
    assert_equal 1, line.chapter
  end

  test "chapter extracts chapter from root text locus" do
    line = Line.new(locus: "VSpk 1.1", raw_line: "test", work: @work)
    assert_equal 1, line.chapter
  end

  test "chapter handles multi-digit chapters" do
    line = Line.new(locus: "AbhTs 15.23", raw_line: "test", work: @work)
    assert_equal 15, line.chapter
  end

  test "chapter returns nil for blank locus" do
    line = Line.new(locus: nil, raw_line: "test", work: @work)
    assert_nil line.chapter
  end

  # Tests for reading_variants method
  test "reading_variants groups readings into ReadingVariant objects" do
    line = lines(:one)
    variants = line.reading_variants

    assert_kind_of Array, variants
    assert variants.all? { |v| v.is_a?(ReadingVariant) }
  end

  test "reading_variants returns empty array for line with no readings" do
    line = lines(:two)
    assert_empty line.reading_variants
  end

  # Tests for variant_adopted? method
  test "variant_adopted? returns false when no variants adopted" do
    line = lines(:one)
    assert_not line.variant_adopted?("श्रुतं", "श्रुतम्")
  end

  test "variant_adopted? returns true for adopted variant" do
    line = lines(:one)
    line.adopt_variant!("श्रुतं", "श्रुतम्")
    assert line.variant_adopted?("श्रुतं", "श्रुतम्")
  end

  test "variant_adopted? returns false for non-adopted variant with same lemma" do
    line = lines(:one)
    line.adopt_variant!("श्रुतं", "श्रुतम्")
    assert_not line.variant_adopted?("श्रुतं", "श्रुतो")
  end

  # Tests for adopt_variant! method
  test "adopt_variant! sets the adopted reading for a lemma" do
    line = lines(:one)
    line.adopt_variant!("श्रुतं", "श्रुतम्")

    assert_equal "श्रुतम्", line.adopted_variants["श्रुतं"]
  end

  test "adopt_variant! replaces previously adopted reading for same lemma" do
    line = lines(:one)
    line.adopt_variant!("श्रुतं", "श्रुतम्")
    line.adopt_variant!("श्रुतं", "श्रुतो")

    assert_equal "श्रुतो", line.adopted_variants["श्रुतं"]
    assert_equal 1, line.adopted_variants.size
  end

  test "adopt_variant! allows multiple lemmas to have adopted variants" do
    line = lines(:one)
    line.adopt_variant!("श्रुतं", "श्रुतम्")
    line.adopt_variant!("देवी", "देव्या")

    assert_equal "श्रुतम्", line.adopted_variants["श्रुतं"]
    assert_equal "देव्या", line.adopted_variants["देवी"]
    assert_equal 2, line.adopted_variants.size
  end

  test "adopt_variant! persists to database" do
    line = lines(:one)
    line.adopt_variant!("श्रुतं", "श्रुतम्")

    line.reload
    assert_equal "श्रुतम्", line.adopted_variants["श्रुतं"]
  end

  # Tests for unadopt_variant! method
  test "unadopt_variant! removes adoption for a lemma" do
    line = lines(:one)
    line.adopt_variant!("श्रुतं", "श्रुतम्")
    line.unadopt_variant!("श्रुतं")

    assert_nil line.adopted_variants["श्रुतं"]
  end

  test "unadopt_variant! does nothing for non-adopted lemma" do
    line = lines(:one)
    line.unadopt_variant!("nonexistent")

    assert_empty line.adopted_variants
  end

  test "unadopt_variant! preserves other adoptions" do
    line = lines(:one)
    line.adopt_variant!("श्रुतं", "श्रुतम्")
    line.adopt_variant!("देवी", "देव्या")
    line.unadopt_variant!("श्रुतं")

    assert_nil line.adopted_variants["श्रुतं"]
    assert_equal "देव्या", line.adopted_variants["देवी"]
  end

  # Tests for adopted_reading_for method
  test "adopted_reading_for returns adopted reading text" do
    line = lines(:one)
    line.adopt_variant!("श्रुतं", "श्रुतम्")

    assert_equal "श्रुतम्", line.adopted_reading_for("श्रुतं")
  end

  test "adopted_reading_for returns nil for non-adopted lemma" do
    line = lines(:one)
    assert_nil line.adopted_reading_for("श्रुतं")
  end

  # Tests for adopted_reading_variants method
  test "adopted_reading_variants returns adopted variants" do
    line = lines(:one)
    line.adopt_variant!("श्रुतं", "श्रुतम्")

    adopted = line.adopted_reading_variants

    assert_equal 1, adopted.size
    assert_equal "श्रुतं", adopted.first.lemma_text
    assert_equal "श्रुतम्", adopted.first.reading_text
  end

  test "adopted_reading_variants returns empty array when none adopted" do
    line = lines(:one)
    assert_empty line.adopted_reading_variants
  end

  # Tests for unique_lemmas_by_iast_position method
  test "unique_lemmas_by_iast_position sorts lemmas by their position in IAST text" do
    # Create a line with IAST text where lemmas appear in specific order
    line = Line.create!(
      work: @work,
      locus: "test.1",
      raw_line: "अद्यापि न निवृत्तो मे संशयः परमेश्वर",
      iast: "adyāpi na nivṛtto me saṃśayaḥ parameśvara / kiṃ rūpaṃ tattvato deva śabdarāśikalāmayam"
    )

    manuscript = manuscripts(:vijnanabhairava_manuscript)

    # Create readings in a different order than they appear in IAST
    # IAST order should be: nivṛtto (pos 10), saṃśayaḥ (pos 21), rūpaṃ (pos 48), tattvato (pos 54), kalāmayam (pos 77)
    line.readings.create!(manuscript: manuscript, lemma_text: "rūpaṃ", reading_text: "rupaṃ")
    line.readings.create!(manuscript: manuscript, lemma_text: "kalāmayam", reading_text: "kalātmakam")
    line.readings.create!(manuscript: manuscript, lemma_text: "saṃśayaḥ", reading_text: "saṃśayā")
    line.readings.create!(manuscript: manuscript, lemma_text: "nivṛtto", reading_text: "nivṛttaṃ")
    line.readings.create!(manuscript: manuscript, lemma_text: "tattvato", reading_text: "tatvato")

    result = line.unique_lemmas_by_iast_position

    assert_equal [ "nivṛtto", "saṃśayaḥ", "rūpaṃ", "tattvato", "kalāmayam" ], result
  end

  test "unique_lemmas_by_iast_position returns readings order when IAST is blank" do
    line = Line.create!(
      work: @work,
      locus: "test.2",
      raw_line: "test line",
      iast: nil
    )

    manuscript = manuscripts(:vijnanabhairava_manuscript)

    line.readings.create!(manuscript: manuscript, lemma_text: "beta", reading_text: "b")
    line.readings.create!(manuscript: manuscript, lemma_text: "alpha", reading_text: "a")

    result = line.unique_lemmas_by_iast_position

    # Should preserve creation order (by_position uses id when lemma_occurrence is nil)
    assert_equal [ "beta", "alpha" ], result
  end

  test "unique_lemmas_by_iast_position returns empty array for line with no readings" do
    line = lines(:two)
    assert_empty line.unique_lemmas_by_iast_position
  end

  test "unique_lemmas_by_iast_position handles lemmas not found in IAST" do
    line = Line.create!(
      work: @work,
      locus: "test.3",
      raw_line: "test",
      iast: "hello world"
    )

    manuscript = manuscripts(:vijnanabhairava_manuscript)

    line.readings.create!(manuscript: manuscript, lemma_text: "world", reading_text: "w")
    line.readings.create!(manuscript: manuscript, lemma_text: "notfound", reading_text: "n")
    line.readings.create!(manuscript: manuscript, lemma_text: "hello", reading_text: "h")

    result = line.unique_lemmas_by_iast_position

    # "hello" at pos 0, "world" at pos 6, "notfound" not found (goes to end)
    assert_equal [ "hello", "world", "notfound" ], result
  end

  # Tests for reading_variants_by_iast_position method
  test "reading_variants_by_iast_position sorts variants by lemma position in IAST" do
    line = Line.create!(
      work: @work,
      locus: "test.4",
      raw_line: "test",
      iast: "adyāpi na nivṛtto me saṃśayaḥ parameśvara / kiṃ rūpaṃ tattvato deva śabdarāśikalāmayam"
    )

    manuscript = manuscripts(:vijnanabhairava_manuscript)

    # Create readings in different order than IAST position
    line.readings.create!(manuscript: manuscript, lemma_text: "rūpaṃ", reading_text: "rupaṃ")
    line.readings.create!(manuscript: manuscript, lemma_text: "nivṛtto", reading_text: "nivṛttaṃ")

    result = line.reading_variants_by_iast_position

    assert_equal 2, result.size
    assert_equal "nivṛtto", result[0].lemma_text
    assert_equal "rūpaṃ", result[1].lemma_text
  end

  test "reading_variants_by_iast_position groups same lemma variants adjacently" do
    line = Line.create!(
      work: @work,
      locus: "test.5",
      raw_line: "test",
      iast: "first word second word"
    )

    m1 = manuscripts(:vijnanabhairava_manuscript)
    m2 = manuscripts(:kashmir_manuscript)

    # Create multiple variants for same lemma
    line.readings.create!(manuscript: m1, lemma_text: "second", reading_text: "sec1")
    line.readings.create!(manuscript: m1, lemma_text: "first", reading_text: "fir1")
    line.readings.create!(manuscript: m2, lemma_text: "second", reading_text: "sec2")

    result = line.reading_variants_by_iast_position

    # Should be: first variants, then second variants (grouped by lemma, ordered by IAST position)
    assert_equal 3, result.size
    assert_equal "first", result[0].lemma_text
    assert_equal "second", result[1].lemma_text
    assert_equal "second", result[2].lemma_text
  end

  test "reading_variants_by_iast_position returns reading_variants when IAST is blank" do
    line = lines(:one)
    line.update_column(:iast, nil)

    # Should return same as reading_variants (no sorting by IAST)
    assert_equal line.reading_variants.map(&:lemma_text), line.reading_variants_by_iast_position.map(&:lemma_text)
  end

  # Tests for overlapping_lemmas method
  test "overlapping_lemmas returns empty array when IAST is blank" do
    line = Line.create!(
      work: @work,
      locus: "test.overlap.1",
      raw_line: "test",
      iast: nil
    )
    assert_empty line.overlapping_lemmas
  end

  test "overlapping_lemmas returns empty array when fewer than 2 unique lemmas" do
    line = Line.create!(
      work: @work,
      locus: "test.overlap.2",
      raw_line: "test",
      iast: "hello world"
    )

    manuscript = manuscripts(:vijnanabhairava_manuscript)
    line.readings.create!(manuscript: manuscript, lemma_text: "hello", reading_text: "hi")

    assert_empty line.overlapping_lemmas
  end

  test "overlapping_lemmas returns empty array for non-overlapping lemmas" do
    line = Line.create!(
      work: @work,
      locus: "test.overlap.3",
      raw_line: "test",
      iast: "hello world goodbye"
    )

    manuscript = manuscripts(:vijnanabhairava_manuscript)
    line.readings.create!(manuscript: manuscript, lemma_text: "hello", reading_text: "hi")
    line.readings.create!(manuscript: manuscript, lemma_text: "goodbye", reading_text: "bye")

    assert_empty line.overlapping_lemmas
  end

  test "overlapping_lemmas detects when one lemma contains another" do
    line = Line.create!(
      work: @work,
      locus: "test.overlap.4",
      raw_line: "test",
      iast: "hello world"
    )

    manuscript = manuscripts(:vijnanabhairava_manuscript)
    # "hello" and "hello world" overlap because "hello world" contains "hello"
    line.readings.create!(manuscript: manuscript, lemma_text: "hello", reading_text: "hi")
    line.readings.create!(manuscript: manuscript, lemma_text: "hello world", reading_text: "hi world")

    overlaps = line.overlapping_lemmas

    assert_equal 1, overlaps.size
    overlap = overlaps.first
    # Shorter lemma "hello" comes first by IAST position (both start at 0)
    assert_includes [ overlap[:lemma1], overlap[:lemma2] ], "hello"
    assert_includes [ overlap[:lemma1], overlap[:lemma2] ], "hello world"
  end

  test "overlapping_lemmas detects partial overlaps" do
    line = Line.create!(
      work: @work,
      locus: "test.overlap.5",
      raw_line: "test",
      iast: "abcdefghij"
    )

    manuscript = manuscripts(:vijnanabhairava_manuscript)
    # "abcde" (0-5) and "cdefg" (2-7) overlap at positions 2-5
    line.readings.create!(manuscript: manuscript, lemma_text: "abcde", reading_text: "a")
    line.readings.create!(manuscript: manuscript, lemma_text: "cdefg", reading_text: "c")

    overlaps = line.overlapping_lemmas

    assert_equal 1, overlaps.size
    overlap = overlaps.first
    assert_includes [ overlap[:lemma1], overlap[:lemma2] ], "abcde"
    assert_includes [ overlap[:lemma1], overlap[:lemma2] ], "cdefg"
  end

  test "overlapping_lemmas returns multiple overlaps when present" do
    line = Line.create!(
      work: @work,
      locus: "test.overlap.6",
      raw_line: "test",
      iast: "abcdefghij klmnopqrst"
    )

    manuscript = manuscripts(:vijnanabhairava_manuscript)
    # First pair: "abcde" and "cdefg" overlap
    line.readings.create!(manuscript: manuscript, lemma_text: "abcde", reading_text: "a")
    line.readings.create!(manuscript: manuscript, lemma_text: "cdefg", reading_text: "c")
    # Second pair: "klmno" and "mnopq" overlap
    line.readings.create!(manuscript: manuscript, lemma_text: "klmno", reading_text: "k")
    line.readings.create!(manuscript: manuscript, lemma_text: "mnopq", reading_text: "m")

    overlaps = line.overlapping_lemmas

    assert_equal 2, overlaps.size
  end

  test "overlapping_lemmas handles lemmas not found in IAST" do
    line = Line.create!(
      work: @work,
      locus: "test.overlap.7",
      raw_line: "test",
      iast: "hello world"
    )

    manuscript = manuscripts(:vijnanabhairava_manuscript)
    line.readings.create!(manuscript: manuscript, lemma_text: "hello", reading_text: "hi")
    line.readings.create!(manuscript: manuscript, lemma_text: "notfound", reading_text: "n")

    # "notfound" is not in IAST, so no overlap should be detected
    assert_empty line.overlapping_lemmas
  end

  # === Tests for generate_editorial_notes_for_lemma ===

  test "generate_editorial_notes_for_lemma generates notes for all variants of a lemma" do
    line = lines(:one)
    lemma = "श्रुतं"

    # Clear existing notes
    line.readings.where(lemma_text: lemma).update_all(editorial_notes: nil)

    notes = line.generate_editorial_notes_for_lemma(lemma, stub: true)

    assert notes.present?
    # All readings for this lemma should have notes now
    line.readings.where(lemma_text: lemma).reload.each do |reading|
      assert reading.editorial_notes.present?, "Reading #{reading.id} should have editorial notes"
    end
  end

  test "generate_editorial_notes_for_lemma returns nil when lemma not found" do
    line = lines(:one)

    result = line.generate_editorial_notes_for_lemma("nonexistent_lemma", stub: true)

    assert_nil result
  end

  test "generate_editorial_notes_for_lemma skips if any reading already has notes" do
    line = lines(:one)
    lemma = "श्रुतं"

    # Set notes on one reading
    reading = line.readings.where(lemma_text: lemma).first
    reading.update!(editorial_notes: "Pre-existing notes")

    result = line.generate_editorial_notes_for_lemma(lemma, stub: true)

    assert_nil result, "Should skip when notes already exist"
  end

  test "generate_editorial_notes_for_lemma proceeds with force option even when notes exist" do
    line = lines(:one)
    lemma = "श्रुतं"

    # Set notes on one reading
    reading = line.readings.where(lemma_text: lemma).first
    reading.update!(editorial_notes: "Old notes")

    result = line.generate_editorial_notes_for_lemma(lemma, stub: true, force: true)

    assert result.present?, "Should proceed when force is true"
    reading.reload
    refute_equal "Old notes", reading.editorial_notes
  end

  # === Tests for generate_all_editorial_notes! ===

  test "generate_all_editorial_notes! generates notes for all unique lemmas" do
    line = lines(:one)

    # Clear all existing notes
    line.readings.update_all(editorial_notes: nil)

    unique_lemmas = line.readings.pluck(:lemma_text).uniq
    assert unique_lemmas.size > 1, "Test requires multiple unique lemmas"

    line.generate_all_editorial_notes!(stub: true)

    # All readings should have notes
    line.readings.reload.each do |reading|
      assert reading.editorial_notes.present?, "Reading #{reading.id} (lemma: #{reading.lemma_text}) should have notes"
    end
  end

  test "generate_all_editorial_notes! skips lemmas that already have notes" do
    line = lines(:one)

    # Clear all notes first
    line.readings.update_all(editorial_notes: nil)

    # Set notes for one lemma
    first_lemma = line.readings.first.lemma_text
    line.readings.where(lemma_text: first_lemma).update_all(editorial_notes: "Pre-existing")

    # Count how many lemmas have notes before
    lemmas_with_notes_before = line.readings.where.not(editorial_notes: nil).pluck(:lemma_text).uniq.count

    line.generate_all_editorial_notes!(stub: true)

    # The pre-existing notes should be preserved
    line.readings.where(lemma_text: first_lemma).reload.each do |r|
      assert_equal "Pre-existing", r.editorial_notes
    end
  end

  test "generate_all_editorial_notes! returns count of lemmas processed" do
    line = lines(:one)

    # Clear all existing notes
    line.readings.update_all(editorial_notes: nil)

    unique_lemmas = line.readings.pluck(:lemma_text).uniq
    result = line.generate_all_editorial_notes!(stub: true)

    assert_equal unique_lemmas.size, result[:processed]
    assert_equal 0, result[:skipped]
  end

  test "generate_all_editorial_notes! reports skipped lemmas" do
    line = lines(:one)

    # Clear all notes then set one
    line.readings.update_all(editorial_notes: nil)
    first_reading = line.readings.first
    first_reading.update!(editorial_notes: "Has notes")

    result = line.generate_all_editorial_notes!(stub: true)

    assert result[:skipped] >= 1, "Should report at least one skipped lemma"
  end
end
