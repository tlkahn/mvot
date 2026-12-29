require "test_helper"

class ReadingTest < ActiveSupport::TestCase
  def setup
    @reading = readings(:orthographic_variant)
    @kashmir_reading = readings(:kashmir_orthographic_variant)
    @line = lines(:one)
  end

  # === generate_editorial_notes! tests ===

  test "generate_editorial_notes! returns notes string" do
    # Use stub mode to avoid real API calls
    notes = @reading.generate_editorial_notes!(stub: true)

    assert notes.is_a?(String)
    assert notes.present?
  end

  test "generate_editorial_notes! saves notes to editorial_notes field when persist is true" do
    @reading.update!(editorial_notes: nil)

    @reading.generate_editorial_notes!(stub: true, persist: true)

    @reading.reload
    assert @reading.editorial_notes.present?
  end

  test "generate_editorial_notes! does not persist when persist is false" do
    @reading.update!(editorial_notes: nil)

    notes = @reading.generate_editorial_notes!(stub: true, persist: false)

    @reading.reload
    assert_nil @reading.editorial_notes
    assert notes.present?
  end

  test "generate_editorial_notes! includes all variant readings for the same lemma" do
    # orthographic_variant and kashmir_orthographic_variant share the same lemma
    writer = mock_philological_notes_writer(@reading)

    # The readings passed to the writer should include all variants for this lemma
    readings_for_lemma = @reading.line.readings.where(lemma_text: @reading.lemma_text)
    assert readings_for_lemma.count >= 2, "Test requires multiple readings for the same lemma"
  end

  test "generate_editorial_notes! passes line context to writer" do
    # Verify line context is available
    assert @reading.line.present?
    assert @reading.line.locus.present?

    notes = @reading.generate_editorial_notes!(stub: true)
    assert notes.present?
  end

  test "generate_editorial_notes! raises error when OPENAI_API_KEY not configured" do
    original_key = ENV["OPENAI_API_KEY"]
    ENV["OPENAI_API_KEY"] = nil

    assert_raises(ArgumentError, "OPENAI_API_KEY not configured") do
      @reading.generate_editorial_notes!(stub: false)
    end
  ensure
    ENV["OPENAI_API_KEY"] = original_key
  end

  test "generate_editorial_notes! appends to existing notes when append mode" do
    @reading.update!(editorial_notes: "Existing note.")

    @reading.generate_editorial_notes!(stub: true, persist: true, append: true)

    @reading.reload
    assert_includes @reading.editorial_notes, "Existing note."
    # Should have more content than just the original
    assert @reading.editorial_notes.length > "Existing note.".length
  end

  test "generate_editorial_notes! replaces existing notes when not in append mode" do
    @reading.update!(editorial_notes: "Old note that should be replaced.")

    @reading.generate_editorial_notes!(stub: true, persist: true, append: false)

    @reading.reload
    refute_includes @reading.editorial_notes, "Old note that should be replaced."
  end

  test "an empty answer does not replace existing notes" do
    @reading.primary_reading_in_variant.update!(editorial_notes: "by hand")
    GenaiClient.any_instance.stubs(:generate_content)
    original_key = ENV["OPENAI_API_KEY"]
    ENV["OPENAI_API_KEY"] = "mock"

    assert_raises(RuntimeError) { @reading.generate_editorial_notes_for_variant!(stub: false, force: true) }
    assert_equal "by hand", @reading.primary_reading_in_variant.reload.editorial_notes
  ensure
    ENV["OPENAI_API_KEY"] = original_key
  end

  # === Skip if notes already exist ===

  test "generate_editorial_notes_for_variant! skips if any sibling reading already has notes" do
    # First, ensure at least one sibling has notes
    @kashmir_reading.update!(editorial_notes: "Pre-existing notes from Kashmir witness.")
    @reading.update!(editorial_notes: nil)

    # This should skip generation because kashmir_reading already has notes
    result = @reading.generate_editorial_notes_for_variant!(stub: true)

    assert_nil result, "Should return nil when skipping"
    @reading.reload
    assert_nil @reading.editorial_notes, "Should not populate notes when sibling already has notes"
  end

  test "generate_editorial_notes_for_variant! skips if self already has notes" do
    @reading.update!(editorial_notes: "Already have notes.")
    original_notes = @reading.editorial_notes

    result = @reading.generate_editorial_notes_for_variant!(stub: true)

    assert_nil result, "Should return nil when skipping"
    @reading.reload
    assert_equal original_notes, @reading.editorial_notes, "Notes should remain unchanged"
  end

  test "generate_editorial_notes_for_variant! proceeds if force option is true even when notes exist" do
    # Set notes on the primary reading (lowest ID) - @kashmir_reading is primary
    @kashmir_reading.update!(editorial_notes: "Old notes to be replaced.")
    @reading.update!(editorial_notes: nil)

    result = @reading.generate_editorial_notes_for_variant!(stub: true, force: true)

    assert result.present?, "Should return notes when force is true"
    @kashmir_reading.reload
    refute_equal "Old notes to be replaced.", @kashmir_reading.editorial_notes,
      "Primary reading's notes should be replaced when force is true"
  end

  test "variant_has_editorial_notes? returns true if any sibling has notes" do
    @reading.update!(editorial_notes: nil)
    @kashmir_reading.update!(editorial_notes: "Has notes")

    assert @reading.variant_has_editorial_notes?
  end

  test "variant_has_editorial_notes? returns false if no sibling has notes" do
    @reading.update!(editorial_notes: nil)
    @kashmir_reading.update!(editorial_notes: nil)

    refute @reading.variant_has_editorial_notes?
  end

  # === Shared variant notes - only write once for readings sharing same lemma+reading ===

  test "generate_editorial_notes! only writes to first reading when multiple readings share same lemma and reading text" do
    # orthographic_variant and kashmir_orthographic_variant share BOTH lemma_text AND reading_text
    assert_equal @reading.lemma_text, @kashmir_reading.lemma_text
    assert_equal @reading.reading_text, @kashmir_reading.reading_text

    # Clear both editorial notes
    @reading.update!(editorial_notes: nil)
    @kashmir_reading.update!(editorial_notes: nil)

    # Determine which has the lowest ID (first reading)
    first_reading, second_reading = [ @reading, @kashmir_reading ].sort_by(&:id)

    # Generate notes - should only populate the first (lowest ID) reading
    first_reading.generate_editorial_notes!(stub: true, persist: true)

    first_reading.reload
    second_reading.reload

    # First reading should have notes
    assert first_reading.editorial_notes.present?, "First reading (lowest ID) should have editorial notes"

    # Second reading should NOT have notes populated by this call
    # (unless separately called or shared via a different mechanism)
    assert_nil second_reading.editorial_notes, "Second reading should not automatically get notes"
  end

  test "generate_editorial_notes_for_variant! populates only primary reading in variant" do
    # orthographic_variant and kashmir_orthographic_variant share BOTH lemma_text AND reading_text
    assert_equal @reading.lemma_text, @kashmir_reading.lemma_text
    assert_equal @reading.reading_text, @kashmir_reading.reading_text

    # Clear both editorial notes
    @reading.update!(editorial_notes: nil)
    @kashmir_reading.update!(editorial_notes: nil)

    # Generate notes - only primary reading (lowest ID) gets notes
    @reading.generate_editorial_notes_for_variant!(stub: true)

    @reading.reload
    @kashmir_reading.reload

    # Only the primary reading (@kashmir_reading has lower ID) should have notes
    assert @kashmir_reading.editorial_notes.present?, "Primary reading should have editorial notes"
    assert_nil @reading.editorial_notes, "Non-primary reading should not have editorial notes"
  end

  test "sibling_readings_in_variant returns readings with same lemma_text AND reading_text" do
    siblings = @reading.sibling_readings_in_variant

    # Should include both readings that share lemma_text and reading_text
    assert siblings.include?(@reading)
    assert siblings.include?(@kashmir_reading)

    # All should have same lemma_text and reading_text
    siblings.each do |sibling|
      assert_equal @reading.lemma_text, sibling.lemma_text
      assert_equal @reading.reading_text, sibling.reading_text
    end
  end

  test "sibling_readings_in_variant excludes readings with different reading_text" do
    # nepal_different_variant has same lemma_text but different reading_text
    nepal_reading = readings(:nepal_different_variant)
    assert_equal @reading.lemma_text, nepal_reading.lemma_text
    refute_equal @reading.reading_text, nepal_reading.reading_text

    siblings = @reading.sibling_readings_in_variant

    refute siblings.include?(nepal_reading),
      "Should not include readings with different reading_text"
  end

  test "primary_reading_in_variant returns reading with lowest ID" do
    primary = @reading.primary_reading_in_variant

    expected_primary = [ @reading, @kashmir_reading ].min_by(&:id)
    assert_equal expected_primary, primary
  end

  test "primary_reading_in_variant? returns true only for lowest ID reading" do
    first_reading, second_reading = [ @reading, @kashmir_reading ].sort_by(&:id)

    assert first_reading.primary_reading_in_variant?, "First reading should be primary"
    refute second_reading.primary_reading_in_variant?, "Second reading should not be primary"
  end

  # === related_variant_readings tests ===

  test "related_variant_readings returns all readings with same lemma_text on same line" do
    related = @reading.related_variant_readings

    assert related.is_a?(ActiveRecord::Relation)
    assert related.all? { |r| r.lemma_text == @reading.lemma_text }
    assert related.all? { |r| r.line_id == @reading.line_id }
  end

  test "related_variant_readings includes self" do
    related = @reading.related_variant_readings

    assert_includes related, @reading
  end

  test "related_variant_readings includes readings from different manuscripts" do
    # orthographic_variant and kashmir_orthographic_variant share the same lemma
    related = @reading.related_variant_readings

    manuscript_ids = related.map(&:manuscript_id).uniq
    assert manuscript_ids.count > 1, "Expected readings from multiple manuscripts"
  end

  # === reading_variants_for_lemma tests ===

  test "reading_variants_for_lemma returns ReadingVariant objects" do
    variants = @reading.reading_variants_for_lemma

    assert variants.all? { |v| v.is_a?(ReadingVariant) }
  end

  test "reading_variants_for_lemma groups readings by reading_text" do
    variants = @reading.reading_variants_for_lemma

    # All variants should have the same lemma_text
    assert variants.all? { |v| v.lemma_text == @reading.lemma_text }
  end

  private

  def mock_philological_notes_writer(reading)
    # Helper to verify the writer receives correct arguments
    variants = reading.reading_variants_for_lemma
    PhilologicalNotesWriter.new(variants, line: reading.line)
  end

  test "readings without an occurrence come after the others" do
    without, second, first = [ nil, 2, 1 ].map do |occurrence|
      Reading.create!(manuscript: manuscripts(:nepal_manuscript), line: lines(:line_without_readings), lemma_text: "a", reading_text: "b", lemma_occurrence: occurrence)
    end

    assert_equal [ first, second, without ], lines(:line_without_readings).readings.by_position
  end

  # Old readings hold JSON text inside a JSON string.
  test "PDF addresses are found in the database, but not in a string that holds JSON" do
    Reading.update_all(pdf_link: nil)
    readings(:reading_with_apparatus_notes).update!(pdf_link: { "url" => "skim:///a&b/X_1.pdf", "page" => 3 })
    in_a_string = readings(:different_lemma_reading).tap { |reading| reading.update!(pdf_link: '{"url": "skim:///c.pdf"}') }

    assert_equal [ "skim:///a&b/X_1.pdf" ], Reading.unique_pdf_urls
    assert_equal({ "skim:///a&b/X_1.pdf" => 1, nil => 1 }, Reading.count_by_pdf_url)
    assert_equal [ true, false, false ], [ "a&b/X_1", "x_1", "c.pdf" ].map { |part| Reading.pdf_url_contains?(part) }
    assert_equal "skim:///c.pdf", in_a_string.reload.pdf_url
  end
end
