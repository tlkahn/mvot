require "application_system_test_case"
require "support/manuscript_pages"

# A verse in a manuscript, as a page of its own and as a panel over another page (#61)
class ManuscriptViewTest < ApplicationSystemTestCase
  include WitnessData
  include ManuscriptPages

  setup do
    @verse, @next_verse, @b28 = verse("VBT 1.2"), verse("VBT 1.3"), manuscript("B28")
    @reading, = record(@verse, @b28, { "saṃśayaḥ" => "saṃśayāḥ" })
  end

  test "the page shows the lines of the verse, also when Turbo opens it or brings it back" do
    add_page(@b28, 1, @verse => [ 0, 1 ])
    add_page(@b28, 2, @next_verse => [ 0 ])
    visit about_path
    page.execute_script("Turbo.visit('#{line_witness_path(@verse, @b28)}')")

    assert_selector ".line-outlines polygon", count: 2
    assert_in_view(*outlines)
    click_link "Next: VBT 1.3"
    assert_current_path line_witness_path(@next_verse, @b28)
    assert_selector ".line-outlines polygon", count: 1
    page.go_back
    assert_current_path line_witness_path(@verse, @b28)
    assert_selector ".line-outlines polygon", count: 2
    assert_selector ".openseadragon-container", count: 1
  end

  test "the next page is the one after the page that is shown, also if the pages are bound out of order" do
    add_page(@b28, 3, @verse => [ 1 ])
    add_page(@b28, 4, @next_verse => [ 0 ])
    add_page(@b28, 5, @verse => [ 0 ])
    visit line_witness_path(@verse, @b28)

    assert_selector ".manuscript-pages button[aria-pressed=true]", text: "p. 5"
    assert_link "Previous page: p. 4"
    assert_no_link "Next page"
    click_button "p. 3"
    assert_no_link "Previous page"
    click_link "Next page: p. 4"
    assert_current_path line_witness_path(@next_verse, @b28, page: 4)
    assert_selector ".line-outlines polygon", count: 1
  end

  test "a reading opens the verse in a panel, and the page under it stays as it is" do
    add_page(@b28, 1, @verse => [ 0, 1 ])
    add_page(@b28, 2, @next_verse => [ 0 ])
    visit line_readings_path(@verse)
    open_panel

    within ".manuscript-panel[open]" do
      assert_selector ".line-outlines polygon", count: 2
      click_link "Next: VBT 1.3"
      assert_selector "h1", text: "B28: VBT 1.3"
      assert_selector ".line-outlines polygon", count: 1
      wait_for "document.activeElement.closest('dialog') !== null"
    end
    assert_current_path line_readings_path(@verse)
    press_escape
    assert_no_selector ".manuscript-panel"
    assert_no_selector "body.modal-open"

    open_panel
    assert_selector ".manuscript-panel h1", text: "B28: VBT 1.2"
    click_button "Close"
    assert_no_selector ".manuscript-panel"
    # The pointer is not on the witness any more
    find(".site-header").hover
    assert_no_selector ".witness-bar"

    open_panel
    click_link "B28: VBT 1.2"
    assert_current_path line_witness_path(@verse, @b28, reading: @reading)
    assert_no_selector ".manuscript-panel"
    assert_no_selector "body.modal-open"
    assert_no_button "Close"
    assert_selector ".line-outlines polygon", count: 2
  end

  test "a panel that is closed while it loads stays closed" do
    add_page(@b28, 1, @verse => [ 0 ])
    visit line_readings_path(@verse)
    open_panel
    assert_selector ".line-outlines polygon"
    page.execute_script(<<~JS)
      const send = window.fetch
      const gate = new Promise(resolve => { window.answer = resolve })
      window.fetch = async (...request) => { window.asked = true; await gate; try { return await send(...request) } finally { window.answered = true } }
    JS
    within(".manuscript-panel") { click_link "Next: VBT 1.3" }
    wait_for "window.asked"
    press_escape
    assert_no_selector ".manuscript-panel"
    page.execute_script("answer()")
    wait_for "window.answered"

    assert_no_selector ".manuscript-panel", wait: 1
    assert_equal 0, page.evaluate_script("document.querySelector('.manuscript-panel turbo-frame').childNodes.length")
    open_panel
    assert_selector ".manuscript-panel h1", text: "B28: VBT 1.2"
  end

  test "a tag in a note opens the verse in a panel, and Escape closes only the panel" do
    add_page(@b28, 1, @verse => [ 0, 1 ])
    write_notes "See {ms:B28}"
    visit about_path
    page.execute_script("localStorage.setItem('meta-state', 'visible')") # the list shows the translations only then

    [ work_lines_path(@verse.work), line_path(@verse) ].each do |path|
      visit path
      assert_tag_opens_panel "#line-#{@verse.id} .translation-container"
      page.driver.browser.action.key_down(:meta).move_to(find(".word-entry-form").native).key_up(:meta).perform
      assert_tag_opens_panel ".word-note:popover-open"
    end
    visit line_readings_path(@verse)
    find("#reading-#{@reading.id} .siglum").hover
    within("#reading-#{@reading.id}") { click_button "Editorial notes" }
    assert_tag_opens_panel "#reading-#{@reading.id}-notes"
  end

  private

  def open_panel
    find(".site-header").hover
    find("#reading-#{@reading.id} .siglum").hover
    within("#reading-#{@reading.id}") { click_link "View Manuscript" }
    assert_selector ".manuscript-panel[open]"
  end

  def write_notes(note)
    @verse.update!(translation_en: note)
    @reading.update!(editorial_notes: note)
    @verse.originals.create!(original: "deva", seq: 1).items.create!(form: "deva", lemma: "deva", pos: "n", gram: "m", gloss: "god", seq: 1, notes: note)
  end

  def assert_tag_opens_panel(note)
    path = page.current_path
    find(note).click_link "B28"
    assert_selector ".manuscript-panel[open] h1", text: "B28: VBT 1.2"
    assert_selector ".manuscript-panel .line-outlines polygon", count: 2
    find(".manuscript-panel h1").hover
    sleep 0.4 # a note on a word closes if the pointer leaves it for longer
    press_escape

    assert_no_selector ".manuscript-panel"
    assert_selector note, text: "See B28"
    assert_current_path path
  end

  def press_escape = page.driver.browser.action.send_keys(:escape).perform

  def wait_for(condition)
    page.document.synchronize { raise Capybara::ElementNotFound, "Not true: #{condition}" unless page.evaluate_script("Boolean(#{condition})") }
  end
end
