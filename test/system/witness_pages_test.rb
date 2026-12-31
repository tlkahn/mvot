require "application_system_test_case"

# The verses as one manuscript reads them
class WitnessPagesTest < ApplicationSystemTestCase
  include WitnessData
  include ActionCable::TestHelper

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

    assert_selector ".orig-text", text: "adyāpi na nivṛtto me saṃśayā parameśvara\nkiṃrūpaṃ tattvato deva śabdarāśikalātmakam"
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
    assert_current_path(/#VBT%201\.2\z/, url: true) # the address names the verse at the top
    [ about, edition ].each { |path| page.execute_script("Turbo.visit(arguments[0])", path); assert_current_path path }
    assert_shown "Edition"
    choose "B28"
    assert_selector "mark", text: "saṃśayā"
    page.execute_script("window.fetch = () => new Promise(() => {})") # only the copy
    [ about, edition ].each { |path| page.execute_script("history.back()"); assert_current_path path }

    assert_no_selector "mark"
    assert_shown "Edition"
  end

  test "a marked word shows the word of the edition for the mouse, for Tab and for a tap" do
    visit line_path(@line, witness: "B28")
    word = find("mark", text: "saṃśayā")
    assert_no_selector "[role=tooltip]"

    word.hover
    assert_selector "[role=tooltip]", text: "Edition: saṃśayaḥ", count: 1
    find("p", text: "Work:").hover
    assert_no_selector "[role=tooltip]"

    word.hover
    page.active_element.send_keys :escape
    assert_no_selector "[role=tooltip]"

    find("p", text: "Work:").hover
    find("select[aria-label=Witness]").send_keys(:tab)
    20.times { break if page.active_element.tag_name == "mark"; page.active_element.send_keys(:tab) }
    assert_equal word, page.active_element
    assert_selector "[role=tooltip]", text: "Edition: saṃśayaḥ", count: 1
    word.send_keys :tab
    assert_selector "[role=tooltip]", text: "Edition: kalāmayam", count: 1
    page.active_element.send_keys :escape
    assert_no_selector "[role=tooltip]"

    page.execute_script("document.activeElement.blur()")
    tap word
    assert_selector "[role=tooltip]", text: "Edition: saṃśayaḥ", count: 1
    tap find("p", text: "Work:")
    assert_no_selector "[role=tooltip]"
  end

  test "the word of the edition is inside the window and not behind the header" do
    verses = (3..12).map { |i| verse("VBT 1.#{i}", "tad asāratayā devi vijñeyaṃ śakrajālavat / māyāsvapnopamaṃ caiva gandharvanagarabhramam") }
    verses.each { |line| record line, @b28, { "tad" => "tat", "devi" => "devī", "śakrajālavat" => "śatrujālavat", "māyāsvapnopamaṃ caiva" => "māyā", "gandharvanagarabhramam" => "nagarabhramam" } }

    [ 360, 1280 ].each do |width|
      page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: width, height: 700, deviceScaleFactor: 1, mobile: false)
      visit work_lines_path(vijnanabhairava, witness: "B28")
      assert_selector "mark", minimum: 50
      [ "center", "start" ].each do |block|
        page.evaluate_script(<<~JS, block).each { |tip| assert_empty tip["outside"], "#{width} px, #{block}: #{tip}" }
          (block => [...document.querySelectorAll("mark")].slice(10, 40).map(word => {
            word.scrollIntoView({ block, behavior: "instant" })
            const header = document.querySelector(".site-header").getBoundingClientRect().bottom
            if (block === "start") scrollBy({ top: -header - 2, behavior: "instant" })
            word.focus({ preventScroll: true })
            const box = word.querySelector("[role=tooltip]").getBoundingClientRect(), own = word.getClientRects()
            const outside = []
            if (!box.width) outside.push("not shown")
            if (box.left < 0 || box.right > document.documentElement.clientWidth) outside.push("side")
            if (box.top < header || box.bottom > innerHeight) outside.push("top or bottom")
            if ([...own].some(part => part.top < box.bottom - 4 && box.top + 4 < part.bottom && part.left < box.right && box.left < part.right)) outside.push("on the word")
            return { text: word.textContent, outside, box }
          }))(arguments[0])
        JS
      end
    end
  ensure
    page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride")
  end

  test "a new analysis keeps the chosen manuscript, also if the verse has to be loaded again" do
    page.execute_script("localStorage.setItem('preferredScript', 'iast')")
    [ nil, "fetch = () => Promise.reject(new TypeError('Failed to fetch'))" ].each do |failure|
      visit work_lines_path(vijnanabhairava, witness: "B28")
      assert_selector "mark", text: "saṃśayā"
      page.execute_script(failure) if failure
      analysis_arrives

      assert_selector "#line-#{@line.id}-decomp[data-loaded=true]", visible: :all
      show_verse
      assert_selector ".orig-text mark", text: "saṃśayā"
      assert_shown "B28"
      assert_selector "[title='Edit IAST text']:disabled", visible: :all
      choose "Edition"
      assert_selector ".orig-text", text: "adyāpi na nivṛtto me saṃśayaḥ"
      @line.originals.destroy_all
    end
  end

  test "an analysis that is late does not bring the text of the edition to another manuscript" do
    record @line, manuscript("C4245"), { "nivṛtto" => "nivṛttaṃ" }
    visit work_lines_path(vijnanabhairava, witness: "B28")
    page.execute_script(<<~JS)
      const now = window.fetch
      window.fetch = (url, ...rest) => String(url.url ?? url).includes("/lines/") ? new Promise(done => window.answer = () => done(now(url, ...rest))) : now(url, ...rest)
    JS
    analysis_arrives
    choose "C4245"
    show_verse
    assert_selector "mark", text: "nivṛttaṃ"
    page.execute_script("window.answer?.()")

    sleep 0.5 # nothing must happen
    assert_selector "mark", text: "nivṛttaṃ", count: 1
  end

  test "a new analysis shows the edition where the edition was" do
    visit work_lines_path(vijnanabhairava)
    click_button "IAST"
    analysis_arrives

    assert_selector "#line-#{@line.id}-decomp[data-loaded=true]", visible: :all
    assert_no_selector "mark"
    assert_no_selector "[title='Edit IAST text']:disabled", visible: :all
  end

  test "on the readings page the verse changes, and the table does not" do
    record @line, manuscript("C4245"), { "saṃśayaḥ" => "saṃśayo" }
    visit line_readings_path(@line)
    table = find(".readings-by-lemma").text
    assert_includes table, "saṃśayo"
    choose "B28"

    assert_selector ".line-iast mark", text: "saṃśayā"
    assert_equal table, find(".readings-by-lemma").text
  end

  test "the mark of an uncertain word does not make the verse higher" do
    heights = %w[certain uncertain].map do |certainty|
      @line.readings.update_all(certainty: certainty)
      visit line_path(@line, witness: "B28")
      assert_selector "mark sup", count: certainty == "certain" ? 0 : 2
      find(".witness-verse").evaluate_script("this.getBoundingClientRect().height")
    end

    assert_equal(*heights)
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

  def tap(element)
    box = element.evaluate_script("this.getBoundingClientRect().toJSON()")
    point = { x: box["left"] + 5, y: box["top"] + box["height"] / 2 }
    page.driver.browser.execute_cdp("Input.dispatchTouchEvent", type: "touchStart", touchPoints: [ point ])
    page.driver.browser.execute_cdp("Input.dispatchTouchEvent", type: "touchEnd", touchPoints: [])
  end

  # A new analysis is open, instead of the verse
  def show_verse
    assert_selector "#line-#{@line.id}-decomp"
    find("#line-#{@line.id} [data-action~='line-card#showOriginal']").click
    assert_no_selector "#line-#{@line.id}-decomp"
  end

  # What LineAnalysisJob sends to all pages with the verse
  def analysis_arrives
    @line.originals.create!(original: "adya", seq: 1)
    stream, = capture_broadcasts("line_#{@line.id}") { LineAnalysisJob.new.send(:broadcast_line_update, @line.reload) }
    page.execute_script("Turbo.renderStreamMessage(arguments[0])", stream)
  end
end
