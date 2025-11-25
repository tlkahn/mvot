require "test_helper"

class ReadingsHelperTest < ActionView::TestCase
  test "render_iast_with_lemma_highlights escapes HTML special characters" do
    line = lines(:one)
    line.iast = "kiṃ <script>alert('xss')</script> vā"

    reading = Reading.new(lemma_text: "kiṃ <script>alert('xss')</script> vā", lemma_occurrence: 0)

    result = render_iast_with_lemma_highlights(line, [ reading ])

    # Should escape the < and > characters
    assert_includes result, "&lt;script&gt;"
    assert_not_includes result, "<script>"
    # But should include the span tags for highlighting
    assert_includes result, "<span class=\"lemma-highlight"
  end

  test "render_iast_with_lemma_highlights handles overlapping highlights" do
    line = lines(:one)
    line.iast = "kiṃ vā navātmabhedena bhairave"

    reading1 = Reading.new(lemma_text: "kiṃ vā", lemma_occurrence: 0)
    reading2 = Reading.new(lemma_text: "vā navātmabhedena", lemma_occurrence: 0)

    result = render_iast_with_lemma_highlights(line, [ reading1, reading2 ])

    # Should have valid HTML without malformed tags
    assert_no_match(/<span[^>]*<span/, result, "Should not have nested or malformed span tags")
    assert_no_match(/&lt;span/, result, "Should not have escaped span tags")

    # Should only keep the first (shorter) highlight when there's a partial overlap
    # The longer "vā navātmabhedena" should be skipped because it overlaps with "kiṃ vā"
    assert_includes result, "<span class=\"lemma-highlight lemma-color-0\">kiṃ vā</span>"
    assert_not_includes result, "vā navātmabhedena</span>"
  end

  test "render_iast_with_lemma_highlights handles fully contained highlights" do
    line = lines(:one)
    line.iast = "kiṃ vā navātmabhedena bhairave"

    # "navātmabhedena" is contained within "vā navātmabhedena"
    reading1 = Reading.new(lemma_text: "navātmabhedena", lemma_occurrence: 0)
    reading2 = Reading.new(lemma_text: "vā navātmabhedena", lemma_occurrence: 0)

    result = render_iast_with_lemma_highlights(line, [ reading1, reading2 ])

    # Should only highlight the longer span, not both
    # Count the number of opening span tags
    span_count = result.scan(/<span class="lemma-highlight/).length
    assert_equal 1, span_count, "Should only have one highlight for contained ranges"
  end

  test "render_iast_with_lemma_highlights returns empty when no readings" do
    line = lines(:one)
    line.iast = "kiṃ vā navātmabhedena"

    result = render_iast_with_lemma_highlights(line, [])

    assert_equal "kiṃ vā navātmabhedena", result
  end

  test "render_iast_with_lemma_highlights returns original text when iast is blank" do
    line = lines(:one)
    line.iast = ""

    reading = Reading.new(lemma_text: "kiṃ vā", lemma_occurrence: 0)

    result = render_iast_with_lemma_highlights(line, [ reading ])

    assert_equal "", result
  end

  test "render_iast_with_lemma_highlights handles multi-word lemmas" do
    line = lines(:one)
    line.iast = "bhedabhinnaṃ vā kiṃ vā śaktitrayātmakam"

    reading = Reading.new(lemma_text: "bhedabhinnaṃ vā kiṃ", lemma_occurrence: 0)

    result = render_iast_with_lemma_highlights(line, [ reading ])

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
end
