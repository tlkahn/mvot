require "application_system_test_case"

# The readings of a verse: which witness reads what, with notes and diff on request
class ReadingsPageTest < ApplicationSystemTestCase
  setup do
    @line = lines(:one)
    @noted = readings(:kashmir_orthographic_variant)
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
    assert_selector "#{notes(@noted)} ul li code", text: "two"
  end

  private

  def visit_readings
    visit line_readings_path(@line)
    page.document.synchronize do
      connected = page.evaluate_script("Boolean(window.Stimulus?.controllers.some(c => c.identifier === 'editorial-notes-editor'))")
      raise Capybara::ElementNotFound, "The page is not ready" unless connected
    end
  end

  def notes(reading) = "#reading-#{reading.id}-notes"

  def edit_note(reading, text)
    find(notes(reading)).hover
    within(notes(reading)) do
      find("[title='Edit editorial notes']").click
      find("textarea").set(text)
      click_button "Save"
    end
  end
end
