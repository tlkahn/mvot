require "application_system_test_case"

class OriginalsTest < ApplicationSystemTestCase
  setup do
    @original = originals(:one)
  end

  test "visiting the index" do
    visit originals_url
    assert_selector "h1", text: "Originals"
  end

  test "should create original" do
    visit originals_url
    click_on "New original"

    fill_in "End char", with: @original.end_char
    fill_in "Line", with: @original.line_id
    fill_in "Original", with: @original.original
    fill_in "Seq", with: @original.seq
    fill_in "Start char", with: @original.start_char
    click_on "Create Original"

    assert_text "Original was successfully created"
    click_on "Back"
  end

  test "should update Original" do
    visit original_url(@original)
    click_on "Edit this original", match: :first

    fill_in "End char", with: @original.end_char
    fill_in "Line", with: @original.line_id
    fill_in "Original", with: @original.original
    fill_in "Seq", with: @original.seq
    fill_in "Start char", with: @original.start_char
    click_on "Update Original"

    assert_text "Original was successfully updated"
    click_on "Back"
  end

  test "should destroy Original" do
    visit original_url(@original)
    click_on "Destroy this original", match: :first

    assert_text "Original was successfully destroyed"
  end
end
