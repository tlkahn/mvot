require "application_system_test_case"

class ToolbarTest < ApplicationSystemTestCase
  setup do
    @work = Work.create!(name: "Vijñānabhairava", category: Work::CATEGORIES.first)
    3.times { |i| add_line("VBh #{i + 1}.1") }
  end

  teardown { page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride") }

  test "the button is in the header, and the menu opens directly below it" do
    visit_verses
    assert_no_selector ".nav-menu"
    open_menu

    button, menu = rect("header .nav-toggle"), rect(".nav-menu")
    assert_in_delta button["bottom"], menu["top"], 12
    assert_operator menu["left"], :<, button["right"]
    assert_operator menu["right"], :>, button["left"]
  end

  test "every entry has an icon and a text, also after its state has changed" do
    visit_verses
    open_menu
    assert_entries_with_icons
    click_button "Show Meta"
    assert_entries_with_icons
    click_button "Reader Mode"
    click_button "Exit Reader"
    open_menu
    assert_entries_with_icons
  end

  test "the entry for the meta data says what it will do" do
    visit_verses
    open_menu
    click_button "Show Meta"
    assert_selector ".line-header"
    click_button "Hide Meta"

    assert_no_selector ".line-header"
    assert_button "Show Meta"
  end

  test "reader mode closes the menu, and the button is back after leaving it" do
    visit_verses
    open_menu
    click_button "Reader Mode"
    assert_selector "body.reading-mode"
    assert_no_selector ".nav-menu"
    assert_no_selector ".nav-toggle"
    click_button "Exit Reader"

    assert_selector ".nav-toggle[aria-expanded=false]"
    assert_no_selector ".nav-menu"
  end

  test "in a narrow window nothing covers the menu" do
    [ 760, 500, 360 ].each do |width|
      resize_to(width)
      visit_verses
      open_menu

      assert_empty page.evaluate_script(<<~JS), "Covered at #{width} px"
        [...document.querySelectorAll(".nav-menu-item")].filter(entry => {
          const box = entry.getBoundingClientRect()
          return [box.left + 2, (box.left + box.right) / 2, box.right - 2]
            .some(x => !entry.contains(document.elementFromPoint(x, (box.top + box.bottom) / 2)))
        }).map(entry => entry.innerText)
      JS
    end
  end

  test "Esc and a click outside close the menu" do
    visit_verses
    open_menu
    find("body").send_keys(:escape)
    assert_no_selector ".nav-menu"
    open_menu
    find("h1").click

    assert_no_selector ".nav-menu"
    assert_selector ".nav-toggle[aria-expanded=false]"
  end

  test "Previous and Next change the chapter and are dimmed at the ends" do
    visit_verses(chapter: 1)
    open_menu
    assert_selector ".nav-menu-item:disabled", text: "Previous"
    click_button "Next"
    assert_current_path work_lines_path(@work, chapter: 2)
    open_menu
    click_button "Next"
    assert_current_path work_lines_path(@work, chapter: 3)
    open_menu
    assert_selector ".nav-menu-item:disabled", text: "Next"
    click_button "Previous"

    assert_current_path work_lines_path(@work, chapter: 2)
  end

  test "the menu is closed after going back to a page that was left with the menu open" do
    visit root_path
    page.execute_script("Turbo.visit('#{work_lines_path(@work, chapter: 1)}')")
    open_menu
    page.execute_script("Turbo.visit('#{about_path}')")
    assert_selector ".about-page"
    page.go_back

    assert_selector ".nav-toggle[aria-expanded=false]"
    assert_no_selector ".nav-menu"
  end

  test "the header fits into the window, with a long name, many edits and a menu of witnesses" do
    manuscript = @work.manuscripts.create!(title: "Nepal", identifiers: { items: [ { type: "siglum", value: "N_A276_14" } ] })
    @work.lines.first.readings.create!(manuscript: manuscript, lemma_text: "kiṃ", reading_text: "kim")
    Version.stubs(:unreviewed).returns(stub(count: 1234))
    other = Work.create!(name: "Īśvarapratyabhijñāvivṛtivimarśinī of Abhinavagupta", category: Work::CATEGORIES.first)
    visit work_lines_path(other)
    page.execute_script("Turbo.visit('#{work_lines_path(@work, chapter: 2)}')")
    assert_selector ".back-button", text: "Īśvara"

    [ 1280, 961, 960, 769, 760, 691, 690, 620, 601, 500, 360 ].each do |width|
      resize_to(width)
      parts = page.evaluate_script(<<~JS)
        [...document.querySelectorAll("header :is(.back-button, .search-container, .witness-picker, .script-selector, .header-right > *)")]
          .map(part => part.getBoundingClientRect().toJSON()).filter(box => box.width > 0)
      JS

      assert_equal 8, parts.size
      outside = parts.reject { |box| box["left"] >= 0 && box["right"] <= width }
      assert_empty outside, "Outside of the window at #{width} px"
      overlaps = parts.combination(2).select do |a, b|
        a["left"] < b["right"] && b["left"] < a["right"] && a["top"] < b["bottom"] && b["top"] < a["bottom"]
      end
      assert_empty overlaps, "On top of each other at #{width} px"
      search = parts[1]
      assert_operator search["width"], :>=, 120, "The search field is too small at #{width} px"
    end
  end

  test "the script selector changes the verses" do
    visit_verses
    { "IAST" => "kiṃ vā", "Devanagari" => "किं वा" }.each do |script, text|
      click_button script

      assert_selector ".script-btn[aria-pressed=true]", count: 1
      assert_selector ".script-btn[title=#{script}][aria-pressed=true]"
      assert_selector ".orig-text", text: text
    end
  end

  test "the copy button of a fragment shows a check mark for a moment and keeps its icon" do
    fragment = SanskritFragment.create!(text: "किं वा", devanagari: "किं वा", text_hash: "toolbar", analysis_data: [])
    visit about_path
    page.execute_script("localStorage.setItem('meta-state', 'visible')")
    visit sanskrit_fragment_path(fragment)
    page.execute_script("Object.defineProperty(navigator, 'clipboard', { value: { writeText: async text => { window.copied = text } } })")
    icon = find(".copy-btn svg.icon")
    click_button "Copy raw verse"

    assert_selector ".copy-btn.is-copied svg.icon", count: 1
    assert_equal "किं वा", page.evaluate_script("window.copied")
    assert_selector ".copy-btn:not(.is-copied) svg.icon", count: 1
    assert_equal icon, find(".copy-btn svg.icon")
  end

  test "an open verse has a close button, but not while the meta data is hidden" do
    line = lines(:one)
    visit about_path
    { "visible" => 1, "hidden" => 0 }.each do |meta, count|
      page.execute_script("localStorage.setItem('meta-state', '#{meta}'); sessionStorage.setItem('line-#{line.id}-ingested', 'true')")
      visit work_lines_path(line.work)

      assert_selector "#line-#{line.id} .line-actions [title='Edit line']"
      assert_selector "#line-#{line.id} .line-actions [title=Close]", count: count
    end
  end

  test "editing a comment keeps the icon of its button" do
    visit admin_version_path(versions(:old_version))
    within(first(".comment-item")) do
      icon = find("[title=Edit] svg.icon")
      { "true" => true, "false" => false }.each do |pressed, form|
        click_button "Edit"
        assert_selector "[title=Edit][aria-pressed=#{pressed}] svg.icon"
        assert_equal form, has_button?("Save", wait: 0)
      end
      click_button "Edit"
      click_button "Cancel"

      assert_selector "[title=Edit][aria-pressed=false]"
      assert_equal icon, find("[title=Edit] svg.icon")
    end
  end

  test "meta data and reader mode apply on pages without the button as well" do
    visit about_path
    assert_no_selector ".nav-toggle"
    assert_selector "body.meta-hidden"
    page.execute_script("localStorage.setItem('meta-state', 'visible'); localStorage.setItem('readingMode', 'true')")
    visit about_path

    assert_selector "body.reading-mode:not(.meta-hidden)"
    click_button "Exit Reader"
    assert_no_selector "body.reading-mode"
  end

  private

  def add_line(locus)
    Line.new(work: @work, locus: locus, raw_line: "किं वा", iast: "kiṃ vā").tap { |line| line.skip_iast_sync = true }.save!
  end

  def visit_verses(chapter: 2) = visit(work_lines_path(@work, chapter: chapter))

  def open_menu
    # The button works as soon as its controller has set up the entries
    assert_selector ".chapter-nav-items:not(.hidden)", visible: :all
    find(".nav-toggle").click
    assert_selector ".nav-menu"
  end

  def assert_entries_with_icons
    entries = all(".nav-menu .nav-menu-item", minimum: 8)
    without = entries.reject { |entry| entry.has_css?("svg.icon", wait: 0) && entry.text.present? }
    assert_empty without.map(&:text)
  end

  def rect(selector) = page.evaluate_script("document.querySelector(#{selector.to_json}).getBoundingClientRect().toJSON()")

  # Headless Chrome counts the frame of the window, and it has a minimum width. The emulation has neither.
  def resize_to(width)
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: width, height: 900, deviceScaleFactor: 1, mobile: false)
  end
end
