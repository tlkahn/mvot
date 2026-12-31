require "application_system_test_case"

# What the editors inside the page have in common, above all while a save runs
class InlineEditorsTest < ApplicationSystemTestCase
  setup do
    @line = lines(:one)
    @line.update_columns(iast: "jagadarṇavamagnānāṃ")
    @reading = readings(:kashmir_orthographic_variant)
    @item = items(:item_with_notes)
  end

  EDITORS = {
    "translation" => { button: "Edit translation", field: :translation_en, new: "A new translation" },
    "verse text" => { button: "Edit IAST text", field: :iast, new: "tārakaṃ" },
    "notes" => { button: "Edit editorial notes", field: :editorial_notes, new: "A new note" },
    "word note" => { button: "Edit note", field: :notes, new: "A new note" }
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

    test "#{name}: no text can be typed while a save runs, and the field keeps the focus" do
      start_saving(editor)
      press_keys "lost"

      assert_equal editor[:new], field.value
      assert_equal field, page.active_element
      finish_saves
      assert_no_selector "textarea"
      assert_equal editor[:new], saved_text(editor)
    end

    test "#{name}: a second Ctrl+Enter during a save sends no second request" do
      start_saving(editor)
      press_keys [ :control, :enter ]

      assert_equal 1, page.evaluate_script("saves")
    end

    test "#{name}: Esc during a save does nothing, and the page does not see the key" do
      start_saving(editor)
      page.execute_script("addEventListener('keydown', () => { window.keyReachedPage = true })")
      press_keys :escape

      assert_equal editor[:new], field.value
      assert_nil page.evaluate_script("window.keyReachedPage")
      finish_saves
      assert_no_selector "textarea"
    end

    test "#{name}: after a failed save the text is still there and can be changed and saved" do
      record(editor).class.any_instance.stubs(:update).returns(false)
      start_saving(editor)
      press_keys :escape
      finish_saves
      within("dialog") { click_button "OK" }
      assert_equal editor[:new], field.value
      record(editor).class.any_instance.unstub(:update)
      press_keys "m"
      click_button "Save"

      assert_no_selector "textarea"
      assert_equal "#{editor[:new]}m", saved_text(editor)
    end
  end

  EDITORS.each do |name, editor|
    test "#{name}: after a click on Save the field has the focus, and the page does not see Esc" do
      open_editor(editor)
      field.set(editor[:new])
      hold_saves
      click_button "Save"
      assert_button "Saving...", disabled: true
      page.execute_script("addEventListener('keydown', () => { window.keyReachedPage = true })")
      press_keys :escape

      assert_equal field, page.active_element
      assert_nil page.evaluate_script("window.keyReachedPage")
    end
  end

  EDITORS.except("word note").each do |name, editor| # its editor closes with the page, see WordNotesTest
    test "#{name}: a save that ends while the page is closed is shown after coming back" do
      start_saving(editor)
      leave
      finish_saves
      page.document.synchronize { raise Capybara::ExpectationNotMet, "Not saved" unless saved_text(editor) == editor[:new] }
      page.go_back
      assert_no_selector "h1", text: "Settings"

      assert_shown editor
    end

    test "#{name}: a save that ends after coming back is shown" do
      start_saving(editor)
      leave
      page.go_back
      assert_selector "textarea"
      finish_saves

      assert_shown editor
    end
  end

  test "a saved verse is shown in lines, in the chosen script, and its editor has the text with the sign between them" do
    visit about_path
    page.execute_script("localStorage.setItem('meta-state', 'visible')")
    visit work_lines_path(@line.work)
    find(".script-selector").click_button("Sharada")
    click_edit(EDITORS["verse text"])
    field.set("kiṃ / deva")
    click_button "Save"
    assert_selector "#line-#{@line.id} .orig-text p", exact_text: "𑆑𑆴𑆁 𑇅\n𑆢𑆼𑆮 𑇆"

    find(".script-selector").click_button("IAST")
    assert_selector "#line-#{@line.id} .orig-text p", exact_text: "kiṃ\ndeva"
    click_edit(EDITORS["verse text"])
    assert_equal "kiṃ / deva", field.value
  end

  test "a saved translation shows its links and its Markdown at once" do
    open_editor(EDITORS["translation"])
    field.set("- See {ms:S. 617}\n- *two*")
    click_button "Save"

    within(".translation-container") do
      assert_selector "li", text: /\ASee S\. 617\z/
      assert_selector "li em", text: "two"
      click_link "S. 617"
    end
    assert_selector ".manuscript-panel[open] h1", text: "S. 617: 1.1"
  end

  test "a draft typed after coming back stays open when the save ends, and Esc shows the saved text" do
    start_saving(EDITORS["translation"])
    leave
    page.go_back
    field.send_keys " and more"
    finish_saves
    assert_selector ".translation-container p", text: /\AA new translation\z/, visible: :all
    assert_equal "A new translation and more", field.value
    field.send_keys :escape

    assert_no_selector "textarea"
    assert_text(/^A new translation$/)
  end

  test "a text saved on another page is shown after going back, and a draft there is kept" do
    open_editor(EDITORS["verse text"])
    field.set("My draft")
    save_in_list "A new translation"
    page.go_back
    assert_link "Export LaTeX"

    assert_equal "My draft", field.value
    assert_selector ".translation-container", text: /\AA new translation\z/
  end

  test "an editor that was only open does not bring back the old text" do
    open_editor(EDITORS["translation"])
    save_in_list "A new translation"
    page.go_back
    assert_link "Export LaTeX"

    assert_shown EDITORS["translation"]
  end

  test "a draft in the list of verses is kept after leaving the page and coming back, also when the address names the verse" do
    visit about_path
    page.execute_script("localStorage.setItem('meta-state', 'visible')") # the list shows the buttons only then
    visit work_lines_path(@line.work)
    assert_current_path(/#1\.\d+\z/, url: true)
    click_edit(EDITORS["translation"])
    field.set("My draft")
    leave
    page.go_back
    assert_current_path work_lines_path(@line.work)

    assert_equal "My draft", field.value
  end

  test "a card that the server made before the save shows the saved text" do
    open_editor(EDITORS["translation"])
    card = page.evaluate_async_script("fetch(location).then(page => page.text()).then(arguments[0])")
    field.set("A new translation")
    click_button "Save"
    assert_no_selector "textarea"
    page.execute_script(<<~JS, card, "line-#{@line.id}")
      const card = new DOMParser().parseFromString(arguments[0], "text/html").getElementById(arguments[1])
      Turbo.renderStreamMessage(`<turbo-stream action="replace" target="${card.id}"><template>${card.outerHTML}</template></turbo-stream>`)
      window.replaced = document.getElementById(card.id)
    JS
    page.document.synchronize { raise Capybara::ExpectationNotMet, "Not replaced" if page.evaluate_script("window.replaced.isConnected") }

    assert_shown EDITORS["translation"]
  end

  test "a page from the server wins over an older save" do
    open_editor(EDITORS["translation"])
    field.set("A new translation")
    click_button "Save"
    assert_no_selector "textarea"
    @line.reload.update!(translation_en: "Changed elsewhere")
    leave
    turbo_visit line_path(@line)

    assert_text "Changed elsewhere"
    assert_no_text "A new translation"
  end

  test "verse text: if it cannot be saved, the message says why" do
    TransliterationService.any_instance.stubs(:healthy?).returns(false)
    open_editor(EDITORS["verse text"])
    field.set("tārakaṃ")
    click_button "Save"

    assert_selector "dialog", text: "Failed to save: Transliteration service is unavailable. Please try again later."
  end

  EDITORS.except("notes").each do |name, editor| # the notes block their button
    test "#{name}: Edit does not reset the text of an open editor" do
      open_editor(editor)
      field.set("My draft")
      click_edit(editor)

      assert_equal "My draft", field.value
      assert_equal field, page.active_element
    end
  end

  test "after leaving the page during a save and coming back, the text can be edited" do
    start_saving(EDITORS["notes"])
    leave
    page.go_back
    assert_selector "textarea"
    assert_button "Save"
    field.send_keys "m"

    assert_equal "A new notem", field.value
  end

  private

  def open_editor(editor)
    if editor[:field] == :editorial_notes
      visit line_readings_path(@line)
      wait_for_controllers
      find("#reading-#{@reading.id} .siglum").hover
      within("#reading-#{@reading.id}") { click_button "Editorial notes" }
    else
      visit line_path(@line)
      wait_for_controllers
    end
    click_edit(editor)
  end

  def start_saving(editor)
    open_editor(editor)
    field.set(editor[:new])
    hold_saves
    press_keys [ :control, :enter ]
    assert_button "Saving...", disabled: true
  end

  def wait_for_controllers
    page.document.synchronize do
      connected = page.evaluate_script("Boolean(window.Stimulus?.controllers.some(c => c.identifier.endsWith('-editor')))")
      raise Capybara::ElementNotFound, "The page is not ready" unless connected
    end
  end

  def turbo_visit(path)
    page.execute_script("Turbo.visit(arguments[0])", path)
    assert_current_path path
    assert_no_selector "html[aria-busy]"
  end

  def leave = turbo_visit("/settings")

  def save_in_list(translation)
    page.execute_script("localStorage.setItem('meta-state', 'visible')") # the list shows the buttons only then
    turbo_visit work_lines_path(@line.work)
    click_edit(EDITORS["translation"])
    field.set(translation)
    click_button "Save"
    assert_no_selector "textarea"
  end

  # On the page, and in the field of the next edit
  def assert_shown(editor)
    assert_no_selector "textarea"
    text = editor[:field] == :iast ? @line.reload.raw_line : editor[:new]
    assert_selector ".line-card p, .editorial-notes-content", text: text
    click_edit(editor)
    assert_equal editor[:new], field.value
  end

  def click_edit(editor)
    return click_word if editor[:field] == :notes
    return within("#reading-#{@reading.id}-notes") { click_button editor[:button] } if editor[:field] == :editorial_notes

    click_verse_button editor[:button], find("#line-#{@line.id}")
  end

  # The note is over the word if its editor is open already
  def click_word
    wait_for_controller "word-note"
    word = find(".word-entry-form[data-item-id='#{@item.id}']")
    page.execute_script("arguments[0].dispatchEvent(new PointerEvent('click', { bubbles: true, metaKey: true }))", word)
  end

  def field = find("textarea")
  def press_keys(keys) = page.active_element.send_keys(keys)
  def record(editor) = { editorial_notes: @reading, notes: @item }.fetch(editor[:field], @line)
  def saved_text(editor) = record(editor).reload[editor[:field]]
end
