require "application_system_test_case"

# The readings of a verse: which witness reads what, with notes and diff on request
class ReadingsPageTest < ApplicationSystemTestCase
  EDITOR = "Enter editorial notes..."

  setup do
    @line = lines(:one)
    @noted = readings(:kashmir_orthographic_variant)
    @plain = readings(:orthographic_variant) # another witness of the same reading, without a note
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
    assert_selector "[title=Diff][aria-expanded=true]", count: 2
    press @noted, "Editorial notes"
    assert_selector ".reading-panel", count: 1, text: "Kashmir witness confirms this reading"
    assert_no_selector "[title=Diff][aria-expanded=true]"
    click_button "Close"
    assert_no_selector ".reading-panel"
    2.times { press @plain, "Diff" }

    assert_no_selector ".reading-panel"
    assert_no_selector "[aria-expanded=true]"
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

  private

  def press(witness, button) = within("#reading-#{witness.id}") { click_button button }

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
