require "application_system_test_case"

# The verses as one manuscript reads them
class WitnessPagesTest < ApplicationSystemTestCase
  include WitnessData

  setup do
    @line = verse("VBT 1.2")
    @b28 = manuscript("B28")
    record @line, @b28, { "saṃśayaḥ" => "saṃśayā", "kalāmayam" => "kalātmakam" }
    visit about_path
    page.execute_script("localStorage.setItem('meta-state', 'visible')")
  end

  test "choosing a manuscript shows its text, and Edition brings back the script that was chosen before" do
    page.execute_script("localStorage.setItem('preferredScript', 'devanagari')")
    visit work_lines_path(vijnanabhairava)
    assert_selector ".orig-text", text: "किं वा"
    choose "B28"

    assert_selector ".orig-text", text: "adyāpi na nivṛtto me saṃśayā parameśvara / kiṃrūpaṃ tattvato deva śabdarāśikalātmakam"
    assert_equal %w[saṃśayā kalātmakam], all(".orig-text mark").map(&:text)
    assert_no_text "किं वा"
    choose "Edition"

    assert_selector ".orig-text", text: "किं वा"
    assert_no_selector "mark"
  end

  test "the verse stays at its place, and the focus on the menu, when another manuscript is chosen" do
    lines = (3..22).map { |i| verse("VBT 1.#{i}", "tad asāratayā devi " * i) }
    visit work_lines_path(vijnanabhairava)
    line = lines[6]
    page.execute_script("document.getElementById('line-#{line.id}').scrollIntoView({ block: 'start', behavior: 'instant' })")
    before = top_of(line)
    assert_operator page.evaluate_script("scrollY"), :>, 500

    %w[B28 Edition].each do |witness|
      choose witness
      assert_selector "mark", count: witness == "B28" ? 2 : 0
      assert_equal "SELECT", page.document.synchronize { page.active_element.tag_name.upcase.tap { |tag| raise Capybara::ExpectationNotMet, tag unless tag == "SELECT" } }
      assert_in_delta before, top_of(line), 2, witness
    end
  end

  test "the choice stays on the way through the work" do
    record verse("VBT 1.3"), @b28, { "navātmabhedena" => "navātmakabhāvana" }
    verse("VBT 2.1", "a / b")
    visit work_lines_path(vijnanabhairava, chapter: 1)
    choose "B28"
    assert_selector "mark", text: "saṃśayā"
    page.refresh
    assert_shown "B28", "saṃśayā"
    click_link "2 var"
    assert_selector ".readings-by-lemma"
    assert_shown "B28", "saṃśayā"
    click_link "Next: VBT 1.3"
    assert_shown "B28", "navātmakabhāvana"
    click_link "Previous: VBT 1.2"
    assert_shown "B28", "saṃśayā"
    page.execute_script("history.go(-3)")
    assert_selector ".chapter-link.active", text: "1"
    assert_shown "B28", "saṃśayā"
    click_link "2", class: "chapter-link"
    assert_text "No reading recorded for B28"
    find(".nav-toggle").click
    click_button "Previous"

    assert_selector ".chapter-link.active", text: "1"
    assert_shown "B28", "saṃśayā"
  end

  test "looking at several manuscripts leaves one entry in the history" do
    manuscript("C4245").then { |c4245| record @line, c4245, { "nivṛtto" => "nivṛttaṃ" } }
    visit root_path
    page.execute_script("Turbo.visit(arguments[0])", work_lines_path(vijnanabhairava))
    assert_shown "Edition"
    { "B28" => "saṃśayā", "C4245" => "nivṛttaṃ" }.each { |witness, word| choose witness; assert_selector "mark", text: word }
    page.go_back
    assert_current_path root_path
    page.go_forward

    assert_shown "C4245", "nivṛttaṃ"
  end

  test "the menu names the text that is shown, also on a copy of the page that Turbo has kept" do
    edition, about = work_lines_path(vijnanabhairava), about_path
    visit edition
    [ about, edition ].each { |path| page.execute_script("Turbo.visit(arguments[0])", path); assert_current_path path }
    assert_shown "Edition"
    choose "B28"
    assert_selector "mark", text: "saṃśayā"
    page.execute_script("window.fetch = () => new Promise(() => {})") # only the copy
    [ about, edition ].each { |path| page.execute_script("history.back()"); assert_current_path path }

    assert_no_selector "mark"
    assert_shown "Edition"
  end

  private

  def choose(witness) = find("select[aria-label=Witness]").select(witness)

  def assert_shown(witness, word = nil)
    assert_selector "select[aria-label=Witness] option:checked", text: witness, exact_text: true
    assert_selector "mark", text: word if word
  end

  # Where the verse is in the window, as soon as the page has settled
  def top_of(line)
    page.evaluate_async_script(<<~JS, "line-#{line.id}")
      const [id, done] = arguments, top = () => document.getElementById(id).getBoundingClientRect().top
      let last = null
      const timer = setInterval(() => { if (top() === last) { clearInterval(timer); done(last) } last = top() }, 150)
    JS
  end
end
