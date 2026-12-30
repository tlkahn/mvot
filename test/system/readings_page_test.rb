require "application_system_test_case"

# The readings of a verse: which witness reads what, with notes and diff on request
class ReadingsPageTest < ApplicationSystemTestCase
  EDITOR = "Enter editorial notes..."

  setup do
    @line = lines(:one)
    @noted = readings(:kashmir_orthographic_variant)
    @plain = readings(:orthographic_variant) # another witness of the same reading, without a note
  end

  test "pointing at a siglum shows its buttons, and nothing moves" do
    visit_readings
    assert_no_selector ".witness-bar"
    before = box(".readings-by-lemma")
    siglum(@noted).hover
    assert_selector ".witness-bar", count: 1
    assert_equal before, box(".readings-by-lemma")

    bar, button = box(".witness-bar"), box("#{witness(@noted)} .siglum")
    assert bar["bottom"] <= button["top"] || bar["top"] >= button["bottom"], "The bar covers the siglum"
    slowly_to find("#{witness(@noted)} [title=Diff]")
    assert_selector "#{witness(@noted)} .witness-bar"
    siglum(@plain).hover
    assert_selector ".witness-bar", count: 1
    assert_selector "#{witness(@plain)} .witness-bar"
    find(".line-header").hover

    assert_no_selector ".witness-bar"
  end

  test "Tab opens the bar and goes through its buttons, and Esc returns to the siglum" do
    visit_readings
    page.execute_script("document.querySelector('.readings-actions a:last-child').focus()")
    first, second = all(".witness").first(2)
    press_key :tab
    assert_equal first.find(".siglum"), page.active_element
    names = first.all(".witness-bar .tool-btn").map { |button| button[:title] }
    assert_operator names.size, :>=, 3
    assert_equal names, names.map { press_key(:tab); page.active_element[:title] }
    press_key :escape
    assert_no_selector ".witness-bar"
    assert_equal first.find(".siglum"), page.active_element
    press_key :enter
    assert_selector ".witness-bar", count: 1
    names.size.times { press_key :tab }
    press_key :tab

    assert_equal second.find(".siglum"), page.active_element
    assert second.has_css?(".witness-bar")
    assert_selector ".witness-bar", count: 1
  end

  test "after Esc in the editor of a first note, the focus is on its siglum" do
    visit_readings
    press @plain, "Editorial notes"
    find(".line-header").hover
    page.active_element.send_keys :escape

    assert_equal siglum(@plain), page.active_element
  end

  test "a tap on a siglum opens its bar, and a tap elsewhere closes it" do
    visit_readings
    tap siglum(@noted)
    assert_selector "#{witness(@noted)} .witness-bar"
    tap find("#{witness(@noted)} [title='Editorial notes']")
    assert_selector ".reading-panel", text: "Kashmir witness confirms this reading"
    assert_selector "#{witness(@noted)} .witness-bar"
    tap siglum(@plain)
    assert_selector ".witness-bar", count: 1
    assert_selector "#{witness(@plain)} .witness-bar"
    tap find(".line-header")

    assert_no_selector ".witness-bar"
  end

  test "the manuscript covers the page and stays open when the pointer leaves, and Esc closes only the manuscript" do
    visit_readings
    press @plain, "View Manuscript"
    assert_selector ".manuscript-panel[open]"
    assert page.evaluate_script("document.querySelector('.site-header').contains(document.elementFromPoint(10, 10)) === false"), "The header is above the manuscript"
    # The pointer leaves the window
    page.execute_script("document.querySelector('#{witness(@plain)}').dispatchEvent(new PointerEvent('pointerleave', { pointerType: 'mouse' }))")
    assert_selector ".manuscript-panel[open] .osd-viewer"
    press_key :escape
    assert_no_selector ".manuscript-panel"

    find(".line-header").hover
    press @plain, "View Manuscript"
    assert_selector ".manuscript-panel[open]"
    press_key :escape
    assert_no_selector ".manuscript-panel"
    assert_selector "#{witness(@plain)} .witness-bar"
  end

  test "the page and each bar fit into the window, also below the header and after resizing" do
    [ @plain, @noted ].each { |reading| reading.update!(reading_text: "vyapadeṣṭrasuśaktyāsānaśaktyāparamārthataḥ") }
    [ 1400, 800, 360 ].each do |width|
      resize_to(width)
      visit_readings
      all(".siglum").each do |siglum|
        [ 200, box(".site-header")["bottom"] + 2 ].each do |top|
          # The bar is placed when the pointer enters the witness. The header does not scroll, so the pointer leaves the witness
          # before the scroll and does not depend on what Chrome makes of a pointer that the page scrolls under.
          find(".site-header").hover
          assert_no_selector ".witness-bar"
          page.execute_script("scrollBy(0, arguments[0].getBoundingClientRect().top - arguments[1])", siglum, top)
          siglum.hover
          assert_bar_fits(width)
        end
      end
      assert_operator page_width, :<=, width
    end

    resize_to(800)
    second = find(".witness + .witness .siglum")
    page.execute_script("arguments[0].scrollIntoView({ block: 'center' })", second)
    tap second
    assert_bar_fits(800)
    resize_to(360)
    assert_bar_fits(360)
  end

  test "a note with a wide table and the editor fit into a narrow window" do
    @noted.update!(editorial_notes: "|#{" Kṣemarāja |" * 12}\n|#{" --- |" * 12}\n\n`#{"a" * 200}`")
    resize_to(360)
    visit_readings
    press @noted, "Editorial notes"
    assert_selector ".reading-panel table"
    assert_operator page_width, :<=, 360
    click_button "Edit editorial notes"

    assert_operator page_width, :<=, 360
  end

  test "a link to a witness shows it below the header" do
    resize_to(800)
    visit line_readings_path(@line, anchor: "reading-#{@noted.id}")
    assert_selector ".readings-by-lemma"

    page.document.synchronize do
      visible = page.evaluate_script(<<~JS, siglum(@noted))
        (siglum => {
          const box = siglum.getBoundingClientRect()
          return scrollY > 0 && siglum.contains(document.elementFromPoint(box.left + box.width / 2, box.top + 1))
        })(arguments[0])
      JS
      raise Capybara::ExpectationNotMet, "The siglum is not visible: #{box("#{witness(@noted)} .siglum")}" unless visible
    end
  end

  test "a bar is closed when the user comes back to the page" do
    visit_readings
    press @plain, "Edit reading"
    assert_selector "h1", text: "Edit Reading"
    page.go_back
    assert_selector ".readings-by-lemma"

    assert_no_selector ".witness-bar"
  end

  test "a note that could not be saved is not called saved, and its text is kept" do
    Reading.any_instance.stubs(:update).returns(false)
    visit_readings
    edit_note(@noted, "A new text")

    within("dialog") { click_button "OK" }
    within(notes(@noted)) do
      assert_no_text "Saved", wait: 0
      assert_field with: "A new text"
    end
  end

  test "a saved note looks as it does after a reload" do
    visit_readings
    edit_note(@noted, "- one\n- `two`")

    assert_selector "#{notes(@noted)} ul li code", text: "two"
    visit_readings
    press @noted, "Editorial notes"
    assert_selector "#{notes(@noted)} ul li code", text: "two"
  end

  test "a long note is shown in full" do
    @noted.update!(editorial_notes: ([ "A paragraph" ] * 60).join("\n\n"))
    visit_readings
    press @noted, "Editorial notes"
    shown, whole = page.evaluate_script("(note => [note.clientHeight, note.scrollHeight])(document.querySelector('#{notes(@noted)} .editorial-notes-content'))")

    assert_operator shown, :>, 1000
    assert_equal whole, shown
  end

  test "a reading has at most one open panel, which can be closed" do
    visit_readings
    press @noted, "Diff"
    assert_selector ".reading-panel", count: 1, text: "Diff"
    assert_selector "[title=Diff][aria-expanded=true]", count: 2, visible: :all
    press @noted, "Editorial notes"
    assert_selector ".reading-panel", count: 1, text: "Kashmir witness confirms this reading"
    assert_no_selector "[title=Diff][aria-expanded=true]", visible: :all
    click_button "Close"
    assert_no_selector ".reading-panel"
    2.times { press @plain, "Diff" }

    assert_no_selector ".reading-panel"
    assert_no_selector "[title=Diff][aria-expanded=true]", visible: :all
  end

  test "closing the diff returns to the witness that opened it" do
    visit_readings
    assert_equal siglum(@plain), find(".witness + .witness .siglum"), "It must not be the first witness"
    press @plain, "Diff"
    page.execute_script("arguments[0].focus()", find(".reading-panel [title=Close]"))
    press_key :enter

    assert_no_selector ".reading-panel"
    assert_equal siglum(@plain), page.active_element
  end

  test "a diff that is opened while an emptied note is being saved stays open" do
    visit_readings
    hold_saves
    edit_note @noted, ""
    press @noted, "Diff"
    assert_selector ".reading-panel .reading-diff"
    assert_selector "#{witness(@noted)} .note-dot"
    finish_saves

    assert_no_selector "#{witness(@noted)} .note-dot"
    assert_selector ".reading-panel .reading-diff"
  end

  test "Notes opens the editor if there is no note, and leaving it closes the panel" do
    visit_readings
    press @plain, "Editorial notes"
    assert_equal find("#{notes(@plain)} textarea"), page.active_element
    click_button "Cancel"
    assert_no_selector ".reading-panel"
    press @plain, "Editorial notes"
    page.active_element.send_keys "draft", :escape
    assert_no_selector ".reading-panel"

    press @noted, "Editorial notes"
    assert_no_selector "textarea"
  end

  test "the dot of a witness follows its note without a reload" do
    visit_readings
    assert_selector "#reading-#{@noted.id} .note-dot"
    assert_no_selector "#reading-#{@plain.id} .note-dot"
    edit_note(@plain, "First note")
    assert_selector "#reading-#{@plain.id} .note-dot"
    assert_text "First note"
    click_button "Edit editorial notes"
    fill_in EDITOR, with: " "
    click_button "Save"

    assert_no_selector "#reading-#{@plain.id} .note-dot"
    assert_no_selector ".reading-panel"
  end

  test "a draft is still there after looking at the diff, and Edit does not reset it" do
    visit_readings
    press @noted, "Editorial notes"
    click_button "Edit editorial notes"
    fill_in EDITOR, with: "My draft"
    assert_no_button "Edit editorial notes"
    press @noted, "Diff"
    press @noted, "Editorial notes"

    assert_field EDITOR, with: "My draft"
    click_button "Cancel"
    assert_text "Kashmir witness confirms this reading"
    assert_button "Edit editorial notes"
  end

  test "the draft of a first note is still there after looking at the diff" do
    visit_readings
    press @plain, "Editorial notes"
    fill_in EDITOR, with: "My first draft"
    press @plain, "Diff"
    press @plain, "Editorial notes"

    assert_field EDITOR, with: "My first draft"
  end

  test "the editor can be read in the dark theme" do
    visit_readings
    page.execute_script("document.documentElement.dataset.theme = 'night'")
    press @plain, "Editorial notes"
    panel, editor = [ notes(@plain), "#{notes(@plain)} textarea" ].map { |element| find(element).style("background-color") }

    assert_equal panel, editor
  end

  test "the page logs no error" do
    page.driver.browser.logs.get(:browser) # of the pages before
    visit_readings

    assert_empty page.driver.browser.logs.get(:browser).map(&:message).grep_v(/favicon/)
  end

  teardown { page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride") }

  private

  def resize_to(width)
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: width, height: 300, deviceScaleFactor: 1, mobile: false)
  end

  def page_width = page.evaluate_script("document.documentElement.scrollWidth")

  # Checks the pixels, so that a bar that is cut off or covered does not count
  def assert_bar_fits(width)
    assert_selector ".witness-bar", count: 1
    page.document.synchronize do
      ends = page.evaluate_script(<<~JS)
        [...document.querySelectorAll(".witness-actions:not([hidden]) .tool-btn")].map(button => {
          const box = button.getBoundingClientRect()
          return button.contains(document.elementFromPoint(box.left + 1, box.top + box.height / 2)) &&
                 button.contains(document.elementFromPoint(box.right - 1, box.top + box.height / 2))
        })
      JS
      raise Capybara::ExpectationNotMet, "Not all buttons can be reached at #{width} px: #{ends}" unless ends.all?
    end
  end

  def tap(element)
    x, y = element.evaluate_script("(box => [box.x + box.width / 2, box.y + box.height / 2])(this.getBoundingClientRect())")
    page.driver.browser.execute_cdp("Input.dispatchTouchEvent", type: "touchStart", touchPoints: [ { x: x, y: y } ])
    page.driver.browser.execute_cdp("Input.dispatchTouchEvent", type: "touchEnd", touchPoints: [])
  end

  def press_key(key) = page.driver.browser.action.send_keys(key).perform

  def witness(reading) = "#reading-#{reading.id}"
  def siglum(reading) = find("#{witness(reading)} .siglum")
  def box(selector) = page.evaluate_script("document.querySelector(#{selector.to_json}).getBoundingClientRect().toJSON()")

  def press(reading, button)
    siglum(reading).hover
    within(witness(reading)) { click_link_or_button button }
  end

  # Like a hand: the pointer passes everything on its way
  def slowly_to(element) = page.driver.browser.action(duration: 400).move_to(element.native).perform

  def visit_readings
    visit line_readings_path(@line)
    page.document.synchronize do
      connected = page.evaluate_script("Boolean(window.Stimulus?.controllers.some(c => c.identifier === 'editorial-notes-editor'))")
      raise Capybara::ElementNotFound, "The page is not ready" unless connected
    end
  end

  def notes(reading) = "#reading-#{reading.id}-notes"

  def edit_note(reading, text)
    press reading, "Editorial notes"
    within(notes(reading)) do
      click_button "Edit editorial notes" unless has_field?(EDITOR, wait: 0)
      fill_in EDITOR, with: text
      click_button "Save"
    end
  end
end
