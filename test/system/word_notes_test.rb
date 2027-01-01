require "application_system_test_case"

# The note on a word of the analysis, in a popover at the word (#113)
class WordNotesTest < ApplicationSystemTestCase
  include WitnessData

  POPOVER = ".word-note:popover-open"

  setup do
    @verse = verse("VBT 1.2")
    @deva = add_word("deva", "The *god*")
    @loka = add_word("loka", nil)
  end

  test "Cmd and pointing at a word shows its note, in both views and on both pages" do
    show_details # the list hides them, and the words with them
    [ work_lines_path(@verse.work), line_path(@verse) ].each do |path|
      open_page path
      click_verse_button "Decompose and analyze this line", find("#line-#{@verse.id}")
      [ ".token", ".word-entry-form" ].each do |view|
        point_with_cmd word("deva", view)
        assert_selector "#{POPOVER} em", text: "god"
        assert_operator popover["top"], :>=, 0
        point_at find(".site-header")
        assert_no_selector POPOVER
      end
    end
  end

  test "the note also shows if Cmd is pressed when the pointer is there already" do
    open_page
    point_at word("deva")
    keys.key_down(:meta).key_up(:meta).perform

    assert_selector POPOVER, text: "The god"
  end

  test "pointing and clicking without Cmd do nothing, and neither does Cmd on a word without a note" do
    open_page
    point_at word("deva")
    assert_no_popover
    word("deva").click
    assert_no_popover
    point_with_cmd word("loka")
    assert_no_popover
  end

  test "the note stays while the pointer is on it, and a link in it can be followed" do
    @deva.update!(notes: "See [the introduction](/about)")
    open_page
    point_with_cmd word("deva")
    point_at find("#{POPOVER} p", text: "See")
    sleep 0.5 # longer than the time to move from the word to the note
    click_link "the introduction"

    assert_current_path about_path
  end

  test "Escape closes the note and leaves the verse as it is, and so does scrolling" do
    open_page
    click_verse_button "Decompose and analyze this line", find("#line-#{@verse.id}")
    point_with_cmd word("deva", ".token")
    assert_selector POPOVER
    keys.send_keys(:escape).perform
    assert_no_selector POPOVER
    assert_selector ".token", text: "deva"

    page.execute_script("document.body.style.minHeight = '300vh'")
    point_with_cmd word("deva")
    assert_selector POPOVER
    page.execute_script("scrollBy(0, 100)")
    assert_no_selector POPOVER
  end

  test "Enter and a tap open the note as well" do
    open_page
    page.execute_script("arguments[0].focus()", word("deva"))
    keys.send_keys(:enter).perform
    assert_selector POPOVER, text: "The god"
    find(".site-header").click
    assert_no_selector POPOVER

    tap word("deva")
    assert_selector POPOVER, text: "The god"
    tap word("loka")
    assert_no_selector POPOVER
  end

  test "the note is always inside the window" do
    @deva.update!(notes: "A long note. " * 150)
    open_page
    [ "position: fixed; right: 0; bottom: 0", "position: fixed; right: 0; top: 0; z-index: 9999" ].each do |corner|
      page.execute_script("arguments[0].style.cssText = arguments[1]", word("deva"), corner)
      point_with_cmd word("deva")
      assert_selector POPOVER

      assert_in_window
      keys.send_keys(:escape).perform
      assert_no_selector POPOVER
    end
  end

  # They stand below each other, and the pointer has to get to the next one
  test "the note and its editor cover no word of the list next to the verse" do
    @deva.update!(notes: "A long note. " * 150)
    open_page
    [ -> { point_with_cmd word("deva") }, -> { click_button "Edit note" } ].each do |open|
      open.call
      assert_operator popover["right"], :<=, word("deva").rect.x
      assert_in_window
    end
  end

  test "the words follow the script of the verse, with and without a note" do
    @deva.update_columns(form: "देव", iast: "deva")
    @loka.update_columns(form: "लोक", iast: "loka", sharada: "𑆬𑆾𑆑")
    open_page
    assert_equal %w[देव लोक], all(".word-entry-form").map(&:text)
    find(".script-btn[data-script-key=iast]").click
    assert_equal %w[deva loka], all(".word-entry-form").map(&:text)
    find(".script-btn[data-script-key=sharada]").click

    assert_equal %w[देव 𑆬𑆾𑆑], all(".word-entry-form").map(&:text)
  end

  test "HTML in backticks is shown as text" do
    @deva.update!(notes: "The scribe wrote `<img src=x onerror=\"window.ran = true\">` & more")
    open_page
    point_with_cmd word("deva")

    assert_selector "#{POPOVER} code", text: "<img src=x onerror=\"window.ran = true\">"
    assert_no_selector "#{POPOVER} img", visible: :all
    assert_nil page.evaluate_script("window.ran")
  end

  test "the icon turns the note into an editor that can be dragged larger, but not out of the window" do
    open_page
    point_with_cmd word("deva")
    note = popover
    click_button "Edit note"
    assert_equal "The *god*", field.value
    assert_equal field, page.active_element
    assert_operator popover["width"], :>, note["width"]

    [ [ 60, 40 ], [ 3000, 3000 ] ].each do |by|
      before = popover
      drag_corner(*by)
      assert_operator popover["width"], :>, before["width"]
      assert_operator popover["height"], :>, before["height"]
      assert_in_window
    end
  end

  test "the editor is inside the window where the word is at its edge" do
    open_page
    page.execute_script("arguments[0].style.cssText = 'position: fixed; right: 0; bottom: 0'", word("deva"))
    click_with_cmd word("deva")

    assert_equal "The *god*", field.value
    assert_in_window
  end

  test "the next editor has the size of the last one, and a note its own" do
    open_page
    click_with_cmd word("deva")
    drag_corner 60, 40
    size = popover.slice("width", "height")
    field.send_keys :escape
    point_with_cmd word("deva")
    assert_operator popover["width"], :<, 300
    click_with_cmd word("loka")

    assert_equal size, popover.slice("width", "height")
  end

  test "Cmd and a click on a word start its note, and both views show it at once" do
    open_page
    click_verse_button "Decompose and analyze this line", find("#line-#{@verse.id}")
    click_with_cmd word("loka")
    assert_equal [ "", "Note on loka" ], [ field.value, field["placeholder"] ]
    field.set("The *world*")
    click_button "Save"
    assert_no_selector POPOVER

    assert_equal "The *world*", @loka.reload.notes
    [ ".token", ".word-entry-form" ].each do |view|
      point_with_cmd word("loka", "#{view}.has-note[tabindex='0'][role=button]")
      assert_selector "#{POPOVER} em", text: "world"
      keys.send_keys(:escape).perform
      assert_no_selector POPOVER
    end
  end

  test "an empty note is no note" do
    open_page
    click_with_cmd word("deva")
    field.set(" ")
    click_button "Save"

    assert_no_selector POPOVER
    assert_no_selector ".has-note, .word-entry-form[tabindex], .word-entry-form[role]"
    point_with_cmd word("deva")
    assert_no_popover
  end

  test "an open editor keeps its text whatever the pointer does, until it is saved or cancelled" do
    open_page
    click_with_cmd word("loka")
    field.set("My draft")
    point_with_cmd word("deva")
    find(".site-header").click
    click_with_cmd word("deva")
    page.execute_script("document.body.style.minHeight = '300vh'; scrollBy(0, 100)")
    sleep 0.4 # a note would be closed by now
    assert_equal [ "My draft", "Note on loka" ], [ field.value, field["placeholder"] ]
    click_button "Save"

    assert_no_selector POPOVER
    assert_equal [ "The *god*", "My draft" ], [ @deva, @loka ].map { |item| item.reload.notes }
  end

  test "an open editor stays inside the window when its word is hidden and the window gets smaller" do
    open_page
    click_with_cmd word("loka")
    field.set("My draft")
    drag_corner 3000, 3000
    page.execute_script("arguments[0].closest('.line-card').style.display = 'none'", word("loka"))
    size = page.current_window.size
    page.current_window.resize_to(700, 600)
    page.evaluate_async_script("requestAnimationFrame(() => requestAnimationFrame(arguments[0]))") # the page hears of it with the next frame
    assert_in_window
    assert_equal "My draft", field.value
  ensure
    page.current_window.resize_to(*size) if size
  end

  test "a heading in a note is not larger than its text" do
    @deva.update_columns(notes: "## Meaning\n\nThe god")
    open_page
    point_with_cmd word("deva")
    sizes = [ "h2", "h2 + p" ].map { |css| find("#{POPOVER} #{css}").style("font-size") }

    assert_equal 1, sizes.uniq.size, sizes.inspect
  end

  test "with the keyboard alone, a note in the list can be read, edited and left, and the next Tab goes on from its word" do
    show_details
    verse("VBT 1.3")
    open_page work_lines_path(@verse.work)
    page.execute_script("document.querySelectorAll('.line-card').forEach(card => card.style.marginBottom = '150vh'); arguments[0].focus()", word("deva"))
    2.times { keys.send_keys(:enter).perform }
    assert_equal field, page.active_element
    assert_equal "The *god*", field.value
    field.send_keys "!", [ :control, :enter ]
    assert_no_selector POPOVER

    assert_equal "The *god*!", @deva.reload.notes
    assert_equal word("deva"), page.active_element
  end

  test "scrolling past the end of a long note does not close it" do
    @deva.update_columns(notes: "A long note. " * 300)
    open_page
    page.execute_script("document.body.style.minHeight = '300vh'")
    point_with_cmd word("deva")
    note = find(POPOVER)
    keys.move_to(note.native).perform
    4.times do
      keys.scroll_from(Selenium::WebDriver::WheelActions::ScrollOrigin.element(note.native), 0, 600).perform
      sleep 0.2
    end

    assert_selector POPOVER
    assert_equal 0, page.evaluate_script("scrollY")
    assert_operator page.evaluate_script("arguments[0].scrollTop", note), :>, 0
  end

  test "Escape in another field leaves an open editor alone" do
    show_details
    open_page work_lines_path(@verse.work)
    click_with_cmd word("loka")
    field.set("My draft")
    search = find("[data-search-target=input]")
    search.click
    search.send_keys "x", :escape

    assert_equal "My draft", field.value
  end

  test "Cancel drops the draft" do
    open_page
    click_with_cmd word("loka")
    field.set("My draft")
    click_button "Cancel"
    assert_no_selector POPOVER
    click_with_cmd word("loka")

    assert_equal "", field.value
    assert_nil @loka.reload.notes
  end

  test "the editor has no link to the page with the other fields of the word" do
    open_page
    click_with_cmd word("loka")

    within(POPOVER) do
      assert_button "Save"
      assert_button "Cancel"
      assert_no_selector "a"
    end
  end

  test "a note that was saved on another page is shown after going back" do
    show_details
    open_page work_lines_path(@verse.work)
    turbo_visit line_path(@verse)
    click_with_cmd word("loka")
    field.set("The world")
    click_button "Save"
    assert_selector ".has-note", text: "loka"
    page.go_back
    assert_selector "h1", text: @verse.work.name

    point_with_cmd word("loka")
    assert_selector POPOVER, text: "The world"
  end

  test "a save that ends after leaving the page and coming back is shown" do
    open_page
    click_with_cmd word("loka")
    field.set("The world")
    hold_saves
    click_button "Save"
    turbo_visit about_path
    page.go_back
    assert_selector ".word-entry-form", text: "loka"
    assert_no_selector POPOVER
    finish_saves

    assert_selector ".has-note", text: "loka"
  end

  test "a note that was changed elsewhere wins over an older save" do
    open_page
    click_with_cmd word("deva")
    field.set("Mine")
    click_button "Save"
    assert_no_selector POPOVER
    @deva.reload.update!(notes: "Changed in the console")
    turbo_visit about_path
    turbo_visit line_path(@verse)

    point_with_cmd word("deva")
    assert_selector POPOVER, text: "Changed in the console"
  end

  test "the question before a new analysis says that the notes on words will be deleted" do
    open_page
    click_verse_button "Decompose and analyze this line", find("#line-#{@verse.id}")
    click_button "Re-analyze verse"
    within("dialog") do
      assert_text "It also deletes the note on 1 word."
      click_button "Cancel"
    end
    click_with_cmd word("deva")
    field.set("")
    click_button "Save"
    assert_no_selector ".has-note"
    click_button "Re-analyze verse"

    assert_selector "dialog", text: "Re-analyze this verse?"
    assert_no_selector "dialog", text: "note"
  end

  private

  def open_page(path = line_path(@verse))
    visit path
    wait_for_controller "word-note"
  end

  def turbo_visit(path)
    page.execute_script("Turbo.visit(arguments[0])", path)
    assert_current_path path
    assert_no_selector "html[aria-busy]"
    wait_for_controller "word-note" unless path == about_path
  end

  def field = find("#{POPOVER} textarea")

  # In steps, because a pointer cannot leave the window
  def drag_corner(right, down)
    corner, (width, height) = popover, page.evaluate_script("[ innerWidth, innerHeight ]")
    x, y = corner["right"].to_i - 5, corner["bottom"].to_i - 5
    keys.move_to_location(x, y).click_and_hold.move_to_location([ x + right, width - 1 ].min, [ y + down, height - 1 ].min).release.perform
  end

  def add_word(form, notes)
    original = @verse.originals.find_or_create_by!(original: "devaloka", seq: 1)
    original.items.create!(form: form, lemma: form, iast: form, pos: "n", gram: "m", gloss: form, seq: original.items.count + 1, notes: notes)
  end

  def word(form, view = ".word-entry-form") = find(view, text: form, exact_text: true)
  def point_at(element) = keys.move_to(element.native).perform

  def tap(element)
    finger = Selenium::WebDriver::Interactions.pointer(:touch, name: "finger")
    page.driver.browser.action(devices: [ finger ]).move_to(element.native).pointer_down(:left).pointer_up(:left).perform
  end

  def assert_no_popover
    sleep 0.3 # it would need a moment to open
    assert_no_selector POPOVER
  end

  def popover = page.evaluate_script("document.querySelector('.word-note').getBoundingClientRect().toJSON()")

  def assert_in_window
    width, height = page.evaluate_script("[ document.documentElement.clientWidth, innerHeight ]")
    assert_operator popover["left"], :>=, 0
    assert_operator popover["top"], :>=, 0
    assert_operator popover["right"], :<=, width
    assert_operator popover["bottom"], :<=, height
  end
end
