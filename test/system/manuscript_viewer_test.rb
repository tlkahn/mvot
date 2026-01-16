require "application_system_test_case"

class ManuscriptViewerTest < ApplicationSystemTestCase
  setup do
    @reading = readings(:orthographic_variant)
    # Ensure test DZI exists (created by rake task tests or manually)
    @dzi_path = Rails.root.join("public/manuscripts/test/page_1.dzi")
    skip "Test DZI not found. Run: bin/rails manuscripts:generate_tiles[test/fixtures/files/test_manuscript.pdf,1,test/page_1]" unless File.exist?(@dzi_path)
  end

  test "reading show page displays View Manuscript button when dzi_path is present" do
    visit reading_path(@reading)

    assert_selector "button", text: "View Manuscript"
  end

  test "reading show page does not display View Manuscript button when dzi_path is absent" do
    @reading.update!(pdf_link: {})
    visit reading_path(@reading)

    assert_no_selector "button", text: "View Manuscript"
  end

  test "clicking View Manuscript button opens modal" do
    visit reading_path(@reading)
    click_button "View Manuscript"

    # Wait for JavaScript to execute
    sleep 0.5
    assert_selector ".ws-modal.ws-open", wait: 5
    assert_selector ".osd-viewer"
  end

  test "modal header shows manuscript title and folio reference" do
    visit reading_path(@reading)
    click_button "View Manuscript"

    within ".ws-modal-header" do
      assert_text @reading.manuscript.title
      assert_text @reading.folio_reference
    end
  end

  test "clicking close button closes the modal" do
    visit reading_path(@reading)
    click_button "View Manuscript"

    assert_selector ".ws-modal.ws-open"

    within ".ws-modal" do
      find(".btn-close").click
    end

    assert_no_selector ".ws-modal.ws-open"
  end

  test "pressing Escape closes the modal" do
    visit reading_path(@reading)
    click_button "View Manuscript"

    assert_selector ".ws-modal.ws-open"

    find("body").send_keys(:escape)

    assert_no_selector ".ws-modal.ws-open"
  end

  test "clicking backdrop closes the modal" do
    visit reading_path(@reading)
    click_button "View Manuscript"

    assert_selector ".ws-modal.ws-open", wait: 5

    # Click on a corner of the backdrop where OSD canvas doesn't cover
    # The backdrop covers the full screen, click near the edge
    page.execute_script("document.querySelector('.ws-modal-backdrop').click()")

    assert_no_selector ".ws-modal.ws-open", wait: 5
  end
end
