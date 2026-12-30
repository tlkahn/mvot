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
    line = lines(:line_without_readings)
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
    line = lines(:line_without_readings)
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

  # === Tests for text_with_adopted_variants ===

  test "text_with_adopted_variants returns iast when no variants adopted" do
    line = Line.create!(
      work: @work,
      locus: "test.adopted.1",
      raw_line: "किं वा नवात्मभेदेन",
      iast: "kiṃ vā navātmabhedena"
    )

    assert_equal "kiṃ vā navātmabhedena", line.text_with_adopted_variants(:iast)
  end

  test "text_with_adopted_variants applies single adopted variant to iast" do
    line = Line.create!(
      work: @work,
      locus: "test.adopted.2",
      raw_line: "किं वा नवात्मभेदेन",
      iast: "kiṃ vā navātmabhedena"
    )
    line.adopt_variant!("navātmabhedena", "navātmabhedana")

    assert_equal "kiṃ vā navātmabhedana", line.text_with_adopted_variants(:iast)
  end

  test "text_with_adopted_variants applies multiple adopted variants to iast" do
    line = Line.create!(
      work: @work,
      locus: "test.adopted.3",
      raw_line: "किं वा नवात्मभेदेन",
      iast: "kiṃ vā navātmabhedena bhairave"
    )
    line.adopt_variant!("kiṃ", "kim")
    line.adopt_variant!("bhairave", "bhairava")

    result = line.text_with_adopted_variants(:iast)
    assert_includes result, "kim"
    assert_includes result, "bhairava"
    refute_includes result, "kiṃ"
    refute_includes result, "bhairave"
  end

  test "text_with_adopted_variants handles multi-word lemmas with flexible whitespace" do
    line = Line.create!(
      work: @work,
      locus: "test.adopted.4",
      raw_line: "test",
      iast: "kiṃ vā navātmabhedena bhairave"
    )
    line.adopt_variant!("kiṃ vā", "kim va")

    assert_equal "kim va navātmabhedena bhairave", line.text_with_adopted_variants(:iast)
  end

  test "text_with_adopted_variants returns raw_line for devanagari script" do
    line = Line.create!(
      work: @work,
      locus: "test.adopted.5",
      raw_line: "किं वा नवात्मभेदेन",
      iast: "kiṃ vā navātmabhedena"
    )

    # Without adopted variants, returns raw_line
    assert_equal "किं वा नवात्मभेदेन", line.text_with_adopted_variants(:devanagari)
  end

  test "text_with_adopted_variants returns sharada field for sharada script" do
    line = Line.new(
      work: @work,
      locus: "test.adopted.6",
      raw_line: "किं वा",
      iast: "kiṃ vā",
      sharada: "𑆑𑆵𑆁 𑆮𑆳"
    )
    line.skip_iast_sync = true
    line.save!

    assert_equal "𑆑𑆵𑆁 𑆮𑆳", line.text_with_adopted_variants(:sharada)
  end

  test "text_with_adopted_variants returns nil when base text is blank" do
    line = Line.create!(
      work: @work,
      locus: "test.adopted.7",
      raw_line: "test",
      iast: nil
    )

    assert_nil line.text_with_adopted_variants(:iast)
  end

  test "text_with_adopted_variants preserves original when variant lemma not found in text" do
    line = Line.create!(
      work: @work,
      locus: "test.adopted.8",
      raw_line: "किं वा",
      iast: "kiṃ vā"
    )
    # Adopt a variant for a lemma that doesn't exist in the text
    line.adopt_variant!("nonexistent", "replacement")

    assert_equal "kiṃ vā", line.text_with_adopted_variants(:iast)
  end

  test "text_with_adopted_variants defaults to iast script" do
    line = Line.create!(
      work: @work,
      locus: "test.adopted.9",
      raw_line: "किं वा",
      iast: "kiṃ vā"
    )

    assert_equal "kiṃ vā", line.text_with_adopted_variants
  end

  test "ingesting an analysis leaves the log level alone" do
    level = Rails.logger.level
    Rails.logger.level = :info

    assert lines(:one).ingest_analysis!('[{"original":"rāmaḥ","items":[{"form":"rāmaḥ","lemma":"rāma","pos":"n","gram":"m","gloss":"g"}]}]')

    assert_equal Logger::INFO, Rails.logger.level
  ensure
    Rails.logger.level = level
  end

  test "a line added later appears at its position in lists, navigation and export" do
    work = Work.create!(name: "Order", slug: "order")
    first, second = %w[ka kha].map { |text| work.lines.create!(raw_line: text) }
    heading = work.lines.create!(raw_line: "uvāca", position: first.id + 0.5)

    assert_equal [ first, heading, second ], work.lines.in_text_order.to_a
    assert_equal [ heading, second, nil ], [ first, heading, second ].map(&:next_line)
    assert_equal [ nil, first, heading ], [ first, heading, second ].map(&:previous_line)

    latex = LatexExporter.new(work, script: :devanagari).export
    assert_operator latex.index("uvāca"), :<, latex.index("kha")
    limited = LatexExporter.new(work, script: :devanagari, max_line_id: first.id).export
    assert_not_includes limited, "uvāca"
  end

  test "navigation reaches every line when lines share a position" do
    work = Work.create!(name: "Order", slug: "order")
    first, last = %w[ka kha].map { |text| work.lines.create!(raw_line: text) }
    headings = %w[uvāca iti].map { |text| work.lines.create!(raw_line: text, position: first.id + 0.5) }
    lines = [ first, *headings, last ]

    assert_equal lines, work.lines.in_text_order.to_a
    assert_equal [ *lines.drop(1), nil ], lines.map(&:next_line)
    assert_equal [ nil, *lines[0..2] ], lines.map(&:previous_line)
  end

  test "an export limited to an added line ends with that line" do
    work = Work.create!(name: "Order", slug: "order")
    first, last = %w[prathama antima].map { |text| work.lines.create!(raw_line: text) }
    headings = %w[uvāca kṣepaka].map { |text| work.lines.create!(raw_line: text, position: first.id + 0.5) }
    exported = ->(limit) { LatexExporter.new(work, script: :devanagari, max_line_id: limit).export.scan(/prathama|uvāca|kṣepaka|antima/) }

    assert_equal %w[prathama], exported.(first.id)
    assert_equal %w[prathama uvāca], exported.(headings.first.id)
    assert_equal %w[prathama uvāca kṣepaka], exported.(headings.last.id)
    assert_equal %w[prathama uvāca kṣepaka antima], exported.(last.id)
    assert_equal %w[prathama uvāca kṣepaka antima], exported.(headings.last.id + 1000)
  end
  test "the padas of a verse, and none without the number of a verse" do
    whole, half = "a / b", "a ."
    { [ "VBT 1.2", whole ] => %w[1.2a 1.2d], [ "VBT 1.7", half ] => %w[1.7a 1.7d], [ "VBT 1.7ab", half ] => %w[1.7a 1.7b],
      [ "VBT 1.5c", half ] => %w[1.5c 1.5c], [ "VBT 1.23", "a / b / c" ] => %w[1.23a 1.23f], [ "VBT १.१२", whole ] => %w[1.12a 1.12d],
      [ "VBT 1.2", nil ] => %w[1.2a 1.2d], [ "VSpkC 1.1:2", whole ] => nil, [ nil, whole ] => nil, [ "VBT", whole ] => nil }.each do |(locus, iast), expected|
      padas = Line.new(locus: locus, iast: iast).padas

      expected ? assert_equal(expected, padas&.map { |chapter, verse, pada| "#{chapter}.#{verse}#{pada}" }, locus) : assert_nil(padas, locus)
    end
  end
  test "the second half of a verse that is split into two lines begins with the third pada" do
    work = Work.create!(name: "Vijñānabhairava")
    [ "VBT 1.7ab", "VBT १.८ab" ].each { |locus| work.lines.create!(locus: locus, raw_line: "किं वा") }

    { [ "VBT 1.7", "a ." ] => "cd", [ "VBT 1.7", "a / b" ] => "cf", [ "VBT 1.7ab", "a ." ] => "ab", [ "VBT १.८", "a ." ] => "cd",
      [ "VBT 1.9", "a ." ] => "ad", [ "VBT 1.17", "a ." ] => "ad" }.each do |(locus, iast), expected|
      assert_equal expected, Line.new(work: work, locus: locus, iast: iast).padas.map(&:last).join, "#{locus}: #{iast}"
    end
  end
end
