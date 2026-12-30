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
      visit path
      click_button "Decompose and analyze this line"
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
    visit line_path(@verse)
    point_at word("deva")
    keys.key_down(:meta).key_up(:meta).perform

    assert_selector POPOVER, text: "The god"
  end

  test "pointing and clicking without Cmd do nothing, and neither does Cmd on a word without a note" do
    visit line_path(@verse)
    point_at word("deva")
    assert_no_popover
    word("deva").click
    assert_no_popover
    point_with_cmd word("loka")
    assert_no_popover
  end

  test "the note stays while the pointer is on it, and a link in it can be followed" do
    @deva.update!(notes: "See [the introduction](/about)")
    visit line_path(@verse)
    point_with_cmd word("deva")
    point_at find("#{POPOVER} p", text: "See")
    sleep 0.5 # longer than the time to move from the word to the note
    click_link "the introduction"

    assert_current_path about_path
  end

  test "Escape closes the note and leaves the verse as it is, and so does scrolling" do
    visit line_path(@verse)
    click_button "Decompose and analyze this line"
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
    visit line_path(@verse)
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
    visit line_path(@verse)
    [ "position: fixed; right: 0; bottom: 0", "position: fixed; right: 0; top: 0; z-index: 9999" ].each do |corner|
      page.execute_script("arguments[0].style.cssText = arguments[1]", word("deva"), corner)
      point_with_cmd word("deva")
      assert_selector POPOVER

      assert_in_window
      keys.send_keys(:escape).perform
      assert_no_selector POPOVER
    end
  end

  test "HTML in backticks is shown as text" do
    @deva.update!(notes: "The scribe wrote `<img src=x onerror=\"window.ran = true\">` & more")
    visit line_path(@verse)
    point_with_cmd word("deva")

    assert_selector "#{POPOVER} code", text: "<img src=x onerror=\"window.ran = true\">"
    assert_no_selector "#{POPOVER} img", visible: :all
    assert_nil page.evaluate_script("window.ran")
  end

  private

  def add_word(form, notes)
    original = @verse.originals.find_or_create_by!(original: "devaloka", seq: 1)
    original.items.create!(form: form, lemma: form, iast: form, pos: "n", gram: "m", gloss: form, seq: original.items.count + 1, notes: notes)
  end

  def word(form, view = ".word-entry-form") = find(view, text: form, exact_text: true)
  def keys = page.driver.browser.action
  def point_at(element) = keys.move_to(element.native).perform
  def point_with_cmd(element) = keys.key_down(:meta).move_to(element.native).key_up(:meta).perform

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
