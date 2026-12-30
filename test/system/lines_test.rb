require "application_system_test_case"

class LinesTest < ApplicationSystemTestCase
  setup do
    @line = lines(:one)
  end

  test "the page of a line shows the meta data, although it is hidden elsewhere" do
    visit line_path(@line)
    assert_text @line.translation_en
    assert_no_selector "body.meta-hidden"
    visit work_lines_path(@line.work)

    assert_selector "body.meta-hidden"
    assert_no_text @line.translation_en
    assert_nil page.evaluate_script("localStorage.getItem('meta-state')")
  end
end
