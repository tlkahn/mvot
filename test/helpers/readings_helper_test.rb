require "test_helper"

class ReadingsHelperTest < ActionView::TestCase
  setup do
    @manuscript = manuscripts(:vijnanabhairava_manuscript)
  end

  test "render_iast_with_lemma_highlights escapes HTML special characters" do
    line = lines(:one)
    line.update!(iast: "kiṃ <script>alert('xss')</script> vā")

    line.readings.create!(manuscript: @manuscript, lemma_text: "kiṃ <script>alert('xss')</script> vā", reading_text: "test", lemma_occurrence: 0)

    result = render_iast_with_lemma_highlights(line, line.readings)

    # Should escape the < and > characters
    assert_includes result, "&lt;script&gt;"
    assert_not_includes result, "<script>"
    # But should include the span tags for highlighting
    assert_includes result, "<span class=\"lemma-highlight"
  end

  test "render_iast_with_lemma_highlights handles overlapping highlights" do
    line = lines(:two)
    line.update!(iast: "kiṃ vā navātmabhedena bhairave")

    line.readings.create!(manuscript: @manuscript, lemma_text: "kiṃ vā", reading_text: "test1", lemma_occurrence: 0)
    line.readings.create!(manuscript: @manuscript, lemma_text: "vā navātmabhedena", reading_text: "test2", lemma_occurrence: 0)

    result = render_iast_with_lemma_highlights(line, line.readings)

    # Should have valid HTML without malformed tags
    assert_no_match(/<span[^>]*<span/, result, "Should not have nested or malformed span tags")
    assert_no_match(/&lt;span/, result, "Should not have escaped span tags")

    # Should only keep the first (shorter) highlight when there's a partial overlap
    # The longer "vā navātmabhedena" should be skipped because it overlaps with "kiṃ vā"
    assert_includes result, "<span class=\"lemma-highlight lemma-color-0\">kiṃ vā</span>"
    assert_not_includes result, "vā navātmabhedena</span>"
  end

  test "render_iast_with_lemma_highlights handles fully contained highlights" do
    line = lines(:two)
    line.update!(iast: "kiṃ vā navātmabhedena bhairave")

    # "navātmabhedena" is contained within "vā navātmabhedena"
    line.readings.create!(manuscript: @manuscript, lemma_text: "navātmabhedena", reading_text: "test1", lemma_occurrence: 0)
    line.readings.create!(manuscript: @manuscript, lemma_text: "vā navātmabhedena", reading_text: "test2", lemma_occurrence: 0)

    result = render_iast_with_lemma_highlights(line, line.readings)

    # Should only highlight the longer span, not both
    # Count the number of opening span tags
    span_count = result.scan(/<span class="lemma-highlight/).length
    assert_equal 1, span_count, "Should only have one highlight for contained ranges"
  end

  test "render_iast_with_lemma_highlights returns empty when no readings" do
    line = lines(:two)
    line.update!(iast: "kiṃ vā navātmabhedena")

    result = render_iast_with_lemma_highlights(line, [])

    assert_equal "kiṃ vā navātmabhedena", result
  end

  test "render_iast_with_lemma_highlights returns original text when iast is blank" do
    line = lines(:two)
    line.update!(iast: "")

    line.readings.create!(manuscript: @manuscript, lemma_text: "kiṃ vā", reading_text: "test", lemma_occurrence: 0)

    result = render_iast_with_lemma_highlights(line, line.readings)

    assert_equal "", result
  end

  test "render_iast_with_lemma_highlights handles multi-word lemmas" do
    line = lines(:two)
    line.update!(iast: "bhedabhinnaṃ vā kiṃ vā śaktitrayātmakam")

    line.readings.create!(manuscript: @manuscript, lemma_text: "bhedabhinnaṃ vā kiṃ", reading_text: "test", lemma_occurrence: 0)

    result = render_iast_with_lemma_highlights(line, line.readings)

    # Should highlight the full phrase
    assert_includes result, "<span class=\"lemma-highlight"
    assert_includes result, "bhedabhinnaṃ vā kiṃ"
  end

  test "lemma_highlight_color_class generates consistent color classes" do
    unique_lemmas = [ "kiṃ vā", "navātmabhedena", "vā navātmabhedena" ]

    color1 = lemma_highlight_color_class("kiṃ vā", unique_lemmas)
    color2 = lemma_highlight_color_class("navātmabhedena", unique_lemmas)
    color3 = lemma_highlight_color_class("vā navātmabhedena", unique_lemmas)

    # Should generate different color classes for different lemmas
    assert_equal "lemma-color-0", color1
    assert_equal "lemma-color-1", color2
    assert_equal "lemma-color-2", color3

    # Should be consistent when called again
    assert_equal color1, lemma_highlight_color_class("kiṃ vā", unique_lemmas)
  end

  test "render_iast_with_lemma_highlights uses IAST position for color assignment" do
    line = lines(:two)
    # IAST: nivṛtto is at position 10, rūpaṃ is at position 48
    line.update!(iast: "adyāpi na nivṛtto me saṃśayaḥ parameśvara / kiṃ rūpaṃ tattvato")

    # Create readings in opposite order from their IAST position
    line.readings.create!(manuscript: @manuscript, lemma_text: "rūpaṃ", reading_text: "rupaṃ", lemma_occurrence: 0)
    line.readings.create!(manuscript: @manuscript, lemma_text: "nivṛtto", reading_text: "nivṛttaṃ", lemma_occurrence: 0)

    result = render_iast_with_lemma_highlights(line, line.readings)

    # nivṛtto should get color-0 (first in IAST), rūpaṃ should get color-1
    assert_includes result, "<span class=\"lemma-highlight lemma-color-0\">nivṛtto</span>"
    assert_includes result, "<span class=\"lemma-highlight lemma-color-1\">rūpaṃ</span>"
  end

  # Tests for pdf_to_image_coordinates helper
  test "pdf_to_image_coordinates transforms and scales with image dimensions" do
    pdf_link = {
      "point" => [ 503, 276 ],
      "page_height" => 626,
      "page_width" => 792,
      "image_width" => 1671,
      "image_height" => 1305
    }
    result = pdf_to_image_coordinates(pdf_link)
    # Scale = 1671/792 = 2.109..., Y = 626 - 276 = 350
    # X = 503 * 2.109 = 1061, Y = 350 * 2.109 = 738
    assert_equal [ 1061, 738 ], result
  end

  test "pdf_to_image_coordinates uses default DPI scale when image dimensions missing" do
    pdf_link = { "point" => [ 455, 515 ], "page_height" => 792 }
    result = pdf_to_image_coordinates(pdf_link)
    # Default scale = 150/72 = 2.0833, Y = 792 - 515 = 277
    # X = 455 * 2.0833 = 948, Y = 277 * 2.0833 = 577
    assert_equal [ 948, 577 ], result
  end

  test "pdf_to_image_coordinates returns nil when page_height missing" do
    pdf_link = { "point" => [ 455, 515 ] }
    assert_nil pdf_to_image_coordinates(pdf_link)
  end

  test "pdf_to_image_coordinates handles nil point gracefully" do
    pdf_link = { "page_height" => 792 }
    assert_nil pdf_to_image_coordinates(pdf_link)
  end

  test "pdf_to_image_coordinates returns nil for non-hash input" do
    assert_nil pdf_to_image_coordinates(nil)
    assert_nil pdf_to_image_coordinates("invalid")
    assert_nil pdf_to_image_coordinates([])
  end

  test "pdf_to_image_coordinates handles string values" do
    pdf_link = { "point" => [ "455", "515" ], "page_height" => "792" }
    result = pdf_to_image_coordinates(pdf_link)
    # Default scale = 150/72 = 2.0833, Y = 792 - 515 = 277
    assert_equal [ 948, 577 ], result
  end

  # Tests for dzi_path helper
  test "dzi_path returns sanitized path when dzi_path is present" do
    reading = readings(:orthographic_variant)
    reading.pdf_link = { "dzi_path" => "test/page.dzi" }
    assert_equal "/manuscripts/test/page.dzi", dzi_path(reading)
  end

  test "dzi_path returns nil when dzi_path is blank" do
    reading = readings(:orthographic_variant)
    reading.pdf_link = { "dzi_path" => "" }
    assert_nil dzi_path(reading)
  end

  test "dzi_path returns nil when pdf_link is nil" do
    reading = readings(:orthographic_variant)
    reading.pdf_link = nil
    assert_nil dzi_path(reading)
  end

  test "dzi_path blocks directory traversal attacks" do
    reading = readings(:orthographic_variant)
    reading.pdf_link = { "dzi_path" => "../../../etc/passwd" }
    assert_nil dzi_path(reading)
  end

  test "dzi_path blocks absolute paths" do
    reading = readings(:orthographic_variant)
    reading.pdf_link = { "dzi_path" => "/etc/passwd" }
    assert_nil dzi_path(reading)
  end

  test "dzi_path allows nested paths without traversal" do
    reading = readings(:orthographic_variant)
    reading.pdf_link = { "dzi_path" => "work/manuscript/page_1.dzi" }
    assert_equal "/manuscripts/work/manuscript/page_1.dzi", dzi_path(reading)
  end
end
