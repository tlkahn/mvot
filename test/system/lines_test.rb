require "application_system_test_case"

class LinesTest < ApplicationSystemTestCase
  setup do
    @line = lines(:one)
  end

  test "the page of a line shows the meta data, although it is hidden elsewhere" do
    visit line_path(@line)
    assert_text @line.translation_en
    assert_no_selector "body.meta-hidden"
    visit work_lines_path(@line.work)

    assert_selector "body.meta-hidden"
    assert_no_text @line.translation_en
    assert_nil page.evaluate_script("localStorage.getItem('meta-state')")
  end

  test "the words of an analysed verse open without a request" do
    LineAnalysisJob.expects(:perform_later).never
    visit line_path(@line)
    click_verse_button "Decompose and analyze this line"

    within ".line-card" do
      assert_selector ".decomp-text .token", count: 2
      assert_no_selector ".loading-mask"
      assert_equal 0, ingest_requests
      click_button "Close"
      assert_no_selector ".decomp-text"
      assert_text @line.raw_line
    end
  end

  test "an analysis that was made in the meantime appears" do
    line = lines(:line_without_readings)
    visit line_path(line)
    assert_selector "#line-#{line.id}-decomp[data-loaded=false]", visible: :all
    add_analysis(line)
    click_verse_button "Decompose and analyze this line"

    assert_selector ".line-card .decomp-text .token", text: "विश्वम्"
    assert_no_selector ".loading-mask"
    assert_equal 1, ingest_requests
    assert_text line.translation_en
    assert_link "Export LaTeX"
  end

  test "a new analysis is shown in the script that was chosen on the page" do
    line = lines(:line_without_readings)
    line.update_columns(iast: "śivaśaktyātmakaṃ viśvam")
    visit line_path(line)
    find(".script-selector").click_button("IAST")
    add_analysis(line)
    line.originals.first.items.first.update_columns(iast: "viśvam")
    click_verse_button "Decompose and analyze this line"

    assert_selector ".decomp-text .token", text: "viśvam"
    click_button "Close"
    assert_selector ".orig-text p", exact_text: "śivaśaktyātmakaṃ viśvam"
  end

  test "an analysis that ends while the page is closed is shown after going back" do
    LineAnalysisJob.stubs(:perform_later)
    line = lines(:line_without_readings)
    visit line_path(line)
    click_verse_button "Decompose and analyze this line"
    assert_selector ".loading-mask"
    assert_current_path(/#line-#{line.id}\z/, url: true)
    click_link "Settings"
    assert_selector "h1", text: "Settings"
    add_analysis(line)
    page.go_back

    assert_selector ".line-card .decomp-text .token", text: "विश्वम्"
    assert_no_selector ".loading-mask"
  end

  test "a saved translation stays when the verse is closed" do
    visit line_path(@line)
    click_verse_button "Edit translation"
    find(".translation-textarea").set("A new translation")
    within(".translation-editor") { click_button "Save" }
    assert_no_selector ".translation-editor"
    find("body").send_keys(:escape)

    assert_text "A new translation"
    assert_no_text @line.translation_en
    assert_equal "A new translation", @line.reload.translation_en
  end

  private

  def add_analysis(line)
    line.originals.create!(original: "विश्वम्", seq: 1).items.create!(form: "विश्वम्", lemma: "विश्व", pos: "noun", gram: "n.sg.nom", gloss: "universe", seq: 1)
  end

  def ingest_requests = page.evaluate_script("performance.getEntriesByType('resource').filter(entry => entry.name.includes('/ingest')).length")
end
