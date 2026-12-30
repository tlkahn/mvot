require "application_system_test_case"

# The notes on a word, in the sidebar next to the verse
class WordSidebarTest < ApplicationSystemTestCase
  include WitnessData

  setup { @verse = verse("VBT 1.2") }

  test "a word note shows HTML in backticks as text" do
    add_word "The scribe wrote `<img src=x onerror=\"window.ran = true\">` & more"
    [ ".word-entry-form", ".decomp-text .token" ].each do |word|
      open_note word

      assert_selector ".word-sidebar code", text: "<img src=x onerror=\"window.ran = true\">"
      assert_no_selector ".word-sidebar .word-notes img", visible: :all
      assert_nil page.evaluate_script("window.ran")
    end
  end

  test "a link in a word note can be followed" do
    add_word "See [the introduction](/about)"
    open_note ".word-entry-form"
    click_link "the introduction"

    assert_current_path about_path
  end

  private

  def add_word(notes)
    @verse.originals.create!(original: "deva", seq: 1).items.create!(form: "deva", lemma: "deva", pos: "n", gram: "m", gloss: "god", seq: 1, notes: notes)
  end

  def open_note(word)
    visit line_path(@verse)
    find(".word-entry-form")
    page.execute_script("document.querySelector(arguments[0]).click()", word) # the split words are hidden at first
    assert_selector ".word-sidebar.open .word-notes"
  end
end
