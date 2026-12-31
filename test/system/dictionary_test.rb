require "application_system_test_case"

# The dictionary entry of a word in the search analysis
class DictionaryTest < ApplicationSystemTestCase
  include WitnessData

  setup do
    verse("VBT 1.2")
    Lemma.create!(lemma: "deva", iast: "deva", definition_html: "<p>heavenly, divine</p>")
    word = { form: "देवः", lemma: "देव", pos: "noun", gram: "nominative singular", gloss: "god" }
    SearchService.any_instance.stubs(:analyze_sanskrit_fragment).returns({ analysis: [ { original: "देवः", items: [ word ] } ], query: "देवः" })
    SanskritScraper::Client.any_instance.expects(:scrape_combined).never
  end

  test "a word in the search analysis opens its entry" do
    analyze
    click_link "deva"

    within("dialog.dictionary") { assert_text "heavenly, divine" }
  end

  test "the search results and the verse stay as they are while the entry is used and closed" do
    analyze
    page.execute_script("addEventListener('keydown', () => { window.keyReachedPage = true })")
    click_link "deva"
    find("dialog.dictionary p", text: "heavenly").click
    assert_selector "body.modal-open"
    page.driver.browser.action.send_keys(:escape).perform

    assert_no_selector "dialog.dictionary"
    assert_no_selector "body.modal-open"
    assert_selector ".analysis-item"
    assert_nil page.evaluate_script("window.keyReachedPage")
  end

  test "a click beside the window closes only the window" do
    analyze
    click_link "deva"
    assert_selector "dialog.dictionary p"
    page.driver.browser.action.move_to_location(20, 700).click.perform

    assert_no_selector "dialog.dictionary"
    assert_selector ".analysis-item"
  end

  test "an answer that comes after the window was closed does not replace the next entry" do
    analyze
    page.execute_script(<<~JS)
      const answers = []
      window.fetch = () => new Promise(resolve => answers.push(resolve))
      window.answer = (i, text) => answers[i](new Response(text))
    JS
    click_link "deva"
    page.driver.browser.action.send_keys(:escape).perform
    assert_no_selector "dialog.dictionary"
    click_link "deva"
    page.execute_script("answer(1, 'new')")
    within("dialog.dictionary") { assert_text "new" }
    page.evaluate_async_script("answer(0, 'old'); setTimeout(arguments[0], 100)")

    assert_equal "new", find("dialog.dictionary [data-dictionary-target=entry]").text
  end

  private

  def analyze
    visit work_lines_path(vijnanabhairava)
    # Tests have no CSRF token, and Sanscript comes from a CDN
    page.execute_script("document.head.insertAdjacentHTML('beforeend', '<meta name=csrf-token>'); window.Sanscript = { t: () => 'deva' }")
    find(".search-input").set("देवःxyz")
    click_button "Analyze"
    assert_selector ".analysis-item"
  end
end
