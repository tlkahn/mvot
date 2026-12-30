require "application_system_test_case"

# What the editors inside the page have in common, above all while a save runs
class InlineEditorsTest < ApplicationSystemTestCase
  setup do
    @line = lines(:one)
    @line.update_columns(iast: "jagadarṇavamagnānāṃ")
    @reading = readings(:kashmir_orthographic_variant)
  end

  EDITORS = {
    "translation" => { button: "Edit translation", field: :translation_en, new: "A new translation" },
    "verse text" => { button: "Edit IAST text", field: :iast, new: "tārakaṃ" },
    "notes" => { button: "Edit editorial notes", field: :editorial_notes, new: "A new note" }
  }

  EDITORS.each do |name, editor|
    test "#{name}: a save closes the editor, and the next edit starts with the saved text" do
      open_editor(editor)
      field.set(editor[:new])
      click_button "Save"
      assert_no_selector "textarea"
      assert_equal editor[:new], saved_text(editor)
      click_edit(editor)

      assert_equal editor[:new], field.value
      assert_button "Save"
    end

    test "#{name}: Esc closes the editor and drops the change" do
      open_editor(editor)
      field.send_keys "draft", :escape
      assert_no_selector "textarea"
      click_edit(editor)

      assert_equal saved_text(editor), field.value
    end
  end

  private

  def open_editor(editor)
    if editor[:field] == :editorial_notes
      visit line_readings_path(@line)
      wait_for_controllers
      find("#reading-#{@reading.id} .siglum").hover
      within("#reading-#{@reading.id}") { click_button "Editorial notes" }
    else
      # The buttons of a verse are part of the meta data, which is hidden at first
      visit work_lines_path(@line.work)
      page.execute_script("localStorage.setItem('meta-state', 'visible')")
      visit work_lines_path(@line.work)
      wait_for_controllers
    end
    click_edit(editor)
  end

  def wait_for_controllers
    page.document.synchronize do
      connected = page.evaluate_script("Boolean(window.Stimulus?.controllers.some(c => c.identifier.endsWith('-editor')))")
      raise Capybara::ElementNotFound, "The page is not ready" unless connected
    end
  end

  def click_edit(editor)
    within(editor[:field] == :editorial_notes ? "#reading-#{@reading.id}-notes" : "#line-#{@line.id}") { click_button editor[:button] }
  end

  def field = find("textarea")
  def record(editor) = editor[:field] == :editorial_notes ? @reading : @line
  def saved_text(editor) = record(editor).reload[editor[:field]]
end
