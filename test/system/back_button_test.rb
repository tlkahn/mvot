require "application_system_test_case"

class BackButtonTest < ApplicationSystemTestCase
  setup do
    @work = works(:one)
    @line = lines(:one)

    # All tests share one browser tab. This page has no JavaScript that remembers it.
    page.visit rails_health_check_path
    page.execute_script("sessionStorage.clear()")
  end

  test "the start page has no back button" do
    visit root_path

    assert_selector "header a[title=Settings]"
    assert_no_selector "header a", text: "MVOT"
    assert_no_selector ".back-button"
  end

  test "a page opened directly leads to its place, and the work to the works list" do
    visit edit_line_path(@line)
    back_button(@work.name).click

    assert_current_path work_lines_path(@work)
    assert_selector "#line-#{@line.id}"
    visit work_lines_path(@work)
    back_button("Works").click

    assert_current_path root_path
  end

  test "the button names the previous page and goes back to it" do
    visit root_path
    click_link "Settings"
    back_button("Works").click

    assert_current_path root_path
    assert_no_selector ".back-button"
    assert_equal 0, page.evaluate_script("history.state.turbo.restorationIndex")
  end

  test "the button knows the previous page after a full page load and a reload" do
    visit root_path
    click_link "Settings"
    assert_selector "h1", text: "Settings"
    page.execute_script("location.href = '#{new_work_path}'")
    assert_selector "h1", text: "New work"
    page.refresh
    back_button("Settings").click

    assert_current_path settings_path
    page.refresh
    back_button("Works").click

    assert_current_path root_path
    assert_no_selector ".back-button"
  end

  test "links within a page do not need a second press" do
    visit root_path
    click_link "About"
    assert_selector ".about-page"
    %w[one two].each do |note|
      page.execute_script("document.querySelector('h1').innerHTML = '<a href=\"##{note}\">#{note}</a>'")
      click_link note
      assert_current_path(/##{note}\z/, url: true)
    end
    back_button("Works").click

    assert_current_path root_path
  end

  test "a form that is sent twice to the same address does not need a second press" do
    # Browsers keep a limited number of entries. history.length does not change any more after that.
    page.execute_script("for (let i = 0; i < 60; i++) history.pushState(null, '')")
    visit root_path
    page.execute_script("Turbo.visit('#{new_admin_markdown_import_path}')")
    2.times do
      page.execute_script("document.body.dataset.old = ''")
      click_button "Import"
      assert_selector "body:not([data-old]) .flash-alert"
    end
    back_button("Works").click

    assert_current_path root_path
  end

  test "a page in a new tab has no previous page" do
    visit root_path
    click_link "About"
    assert_selector ".about-page"
    key = page.evaluate_script("navigator.platform").start_with?("Mac") ? :meta : :control
    tab = window_opened_by { find("header a[title=Settings]").click(key) }

    within_window(tab) { assert back_button("Works")[:href].end_with?(root_path) }
    tab_of_button = window_opened_by { back_button("Works").click(key) }
    within_window(tab_of_button) { assert_no_selector ".back-button" }
    assert_current_path about_path
  end

  test "the button names the work of the verses" do
    @work.update!(name: "Śivasūtra")
    visit work_lines_path(@work)
    click_link "Settings"

    assert back_button("Śivasūtra")
  end

  test "a decomposed verse does not need a second press" do
    visit root_path
    page.execute_script("localStorage.setItem('meta-state', 'visible'); Turbo.visit('#{work_lines_path(@work)}')")
    assert_selector ".line-card"
    length = page.evaluate_script("history.length")
    [ @line, lines(:two) ].each do |line|
      click_verse_button "Decompose and analyze this line", find("#line-#{line.id}")
      assert_selector "#line-#{line.id} [data-line-card-target=decomp]"
    end

    assert_equal length, page.evaluate_script("history.length")
    back_button("Works").click
    assert_current_path root_path
  end

  test "after saving, the button skips the form" do
    visit root_path
    page.execute_script("Turbo.visit('#{new_work_path}')")
    fill_in "Name", with: "Śivasūtra"
    select Work::CATEGORIES.first, from: "Category"
    click_button "Create Work"
    assert_text "Work was successfully created."
    back_button("Works").click

    assert_current_path root_path
    assert_no_selector ".back-button"
  end

  test "after saving a line, whose form is sent without Turbo, the button skips the form" do
    visit root_path
    page.execute_script("Turbo.visit('#{edit_line_path(@line)}')")
    click_button "Save Changes"
    assert_text "Line was successfully updated."

    assert back_button("Works")[:href].end_with?(root_path)
    back_button("Works").click
    assert_no_selector ".back-button"
  end

  test "a form that came back with errors and was then saved is skipped as well" do
    TransliterationService.any_instance.stubs(:healthy?).returns(false)
    visit root_path
    page.execute_script("Turbo.visit('#{edit_line_path(@line)}')")
    fill_in "line_iast", with: "kiṃ vā"
    click_button "Save Changes"
    assert_text "Transliteration service is unavailable"
    fill_in "line_iast", with: ""
    click_button "Save Changes"
    assert_text "Line was successfully updated."
    back_button("Works").click

    assert_current_path root_path
  end

  test "a form that was not sent is not skipped" do
    visit edit_line_path(@line)
    click_link "Settings"
    back_button("Editing line").click

    assert_current_path edit_line_path(@line)
  end

  test "a form with errors is not skipped" do
    visit new_work_path
    click_button "Create Work"
    assert_text "Name can't be blank"
    click_link "Settings"

    assert back_button("New work")
  end

  test "a form that did not reach the server is not skipped" do
    visit new_work_path
    page.execute_script("window.realFetch = fetch; window.fetch = () => Promise.reject(new TypeError('Load failed'))")
    page.execute_script("addEventListener('turbo:submit-end', () => { window.fetch = realFetch; document.body.dataset.failed = '' })")
    click_button "Create Work"
    assert_selector "body[data-failed]"
    click_link "Settings"

    assert back_button("New work")
  end

  test "a sent form that the user opens again is not skipped" do
    visit edit_line_path(@line)
    click_button "Save Changes"
    assert_text "Line was successfully updated."
    page.go_back
    assert_selector "h1", text: "Editing line"
    wait_for_javascript
    click_link "Settings"

    assert back_button("Editing line")
  end

  test "a form is not skipped if the user does not confirm" do
    visit edit_reading_path(readings(:one))
    click_button "Delete"
    within("dialog") { click_button "Cancel" }
    click_link "Settings"

    back_button("Back").click
    assert_current_path edit_reading_path(readings(:one))
  end

  test "the import form is not skipped after a dry run" do
    visit new_admin_markdown_import_path
    fill_in "markdown_text", with: "### Work\n\nverse // 1.1"
    check "dry_run"
    click_button "Import"
    assert_text "Import Preview"
    back_button("Back").click

    assert_current_path new_admin_markdown_import_path
  end

  test "a page that stays open after sending something is not skipped" do
    version = versions(:old_version)
    visit admin_version_path(version)
    within(first(".comment-item")) do
      click_button "Edit"
      fill_in "version_comment[body]", with: "Changed"
      click_button "Save"
    end
    assert_selector ".comment-body", text: "Changed"
    click_link "Settings"
    back_button("Back").click

    assert_current_path admin_version_path(version)
  end

  test "the works list is one page, although it has two addresses" do
    visit root_path
    click_link "Works"

    assert_current_path works_path
    assert_no_selector ".back-button"
  end

  test "a form with errors does not hide the page with the same address" do
    TransliterationService.any_instance.stubs(:healthy?).returns(false)
    visit line_path(@line)
    page.execute_script("Turbo.visit('#{edit_line_path(@line)}')")
    fill_in "line_iast", with: "kiṃ vā"
    click_button "Save Changes"
    assert_text "Transliteration service is unavailable"
    assert_current_path line_path(@line)
    back_button("Back").click

    assert_no_text "Transliteration service is unavailable"
    assert_current_path line_path(@line)
    assert_no_selector "h1", text: "Editing line"
  end

  private

  def visit(path)
    super
    wait_for_javascript
  end

  def back_button(label)
    wait_for_javascript
    find(".back-button", text: label, exact_text: true)
  end

  # A link that is clicked earlier works, but leaves no record of the page.
  def wait_for_javascript
    page.document.synchronize do
      connected = page.evaluate_script("Boolean(window.Stimulus?.controllers.some(c => c.identifier === 'back'))")
      raise Capybara::ElementNotFound, "The back button is not connected" unless connected
    end
  end
end
