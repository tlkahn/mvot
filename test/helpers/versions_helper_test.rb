require "test_helper"

class VersionsHelperTest < ActionView::TestCase
  include VersionsHelper

  test "render_character_diff returns no change for identical strings" do
    result = render_character_diff("same", "same")
    assert_match "no change", result
  end

  test "render_character_diff returns no change for both nil" do
    result = render_character_diff(nil, nil)
    assert_match "no change", result
  end

  test "render_character_diff handles nil before" do
    result = render_character_diff(nil, "new")
    assert_match "diff-added", result
    assert_match ">n<", result
    assert_match ">e<", result
    assert_match ">w<", result
  end

  test "render_character_diff handles nil after" do
    result = render_character_diff("old", nil)
    assert_match "diff-deleted", result
    assert_match ">o<", result
    assert_match ">l<", result
    assert_match ">d<", result
  end

  test "render_character_diff shows deleted characters" do
    result = render_character_diff("hello", "hllo")
    assert_match "diff-deleted", result
    assert_match ">e<", result
  end

  test "render_character_diff shows added characters" do
    result = render_character_diff("hllo", "hello")
    assert_match "diff-added", result
    assert_match ">e<", result
  end

  test "render_character_diff shows unchanged characters" do
    result = render_character_diff("abc", "adc")
    assert_match "diff-unchanged", result
    assert_match ">a<", result
    assert_match ">c<", result
  end

  test "render_character_diff handles complete replacement" do
    result = render_character_diff("old", "new")
    assert_match "diff-deleted", result
    assert_match "diff-added", result
  end

  test "render_character_diff handles Sanskrit text" do
    result = render_character_diff("श्रुतं", "श्रुतम्")
    # Should show some diff
    assert_match "diff-", result
  end

  test "render_character_diff handles IAST text" do
    result = render_character_diff("navātmabhedena", "navātmabhedana")
    assert_match "diff-deleted", result
    assert_match "diff-added", result
  end

  test "render_character_diff returns html_safe string" do
    result = render_character_diff("a", "b")
    assert result.html_safe?
  end

  test "render_character_diff handles empty string before" do
    result = render_character_diff("", "new")
    assert_match "diff-added", result
  end

  test "render_character_diff handles empty string after" do
    result = render_character_diff("old", "")
    assert_match "diff-deleted", result
  end
end
