require "application_system_test_case"

class ManuscriptViewerTest < ApplicationSystemTestCase
  setup do
    @reading = readings(:orthographic_variant)
    # Ensure test DZI exists (created by rake task tests or manually)
    @dzi_path = Rails.root.join("public/manuscripts/test/page_1.dzi")
    skip "Test DZI not found. Run: bin/rails manuscripts:generate_tiles[test/fixtures/files/test_manuscript.pdf,1,test/page_1]" unless File.exist?(@dzi_path)
  end

  test "reading show page displays View Manuscript link when dzi_path is present" do
    visit reading_path(@reading)

    assert_selector "a", text: "View Manuscript"
  end

  test "reading show page does not display View Manuscript link when dzi_path is absent" do
    @reading.update!(pdf_link: {})
    visit reading_path(@reading)

    assert_no_selector "a", text: "View Manuscript"
  end

  test "clicking View Manuscript opens the panel" do
    visit reading_path(@reading)
    click_link "View Manuscript"

    assert_selector ".manuscript-panel[open]", wait: 5
    assert_selector ".osd-viewer"
  end

  test "the header of the panel shows the siglum and the verse" do
    visit reading_path(@reading)
    click_link "View Manuscript"

    within ".manuscript-view-header" do
      assert_text "#{@reading.manuscript.siglum}: #{@reading.line.locus}"
    end
  end

  test "clicking close button closes the panel" do
    visit reading_path(@reading)
    click_link "View Manuscript"

    assert_selector ".manuscript-panel[open]"

    click_button "Close"

    assert_no_selector ".manuscript-panel[open]"
  end

  test "pressing Escape closes the panel" do
    visit reading_path(@reading)
    click_link "View Manuscript"

    assert_selector ".manuscript-panel[open]"

    find("body").send_keys(:escape)

    assert_no_selector ".manuscript-panel[open]"
  end

  test "clicking backdrop closes the panel" do
    visit reading_path(@reading)
    click_link "View Manuscript"

    assert_selector ".manuscript-panel[open]", wait: 5

    page.driver.browser.action.move_to_location(5, 5).click.perform

    assert_no_selector ".manuscript-panel[open]", wait: 5
  end
end
