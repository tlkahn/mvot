require "application_system_test_case"

class BackButtonTest < ApplicationSystemTestCase
  setup do
    @work = works(:one)
    @line = lines(:one)

    # All tests share one browser tab. This page has no JavaScript that remembers it.
    visit rails_health_check_path
    page.execute_script("sessionStorage.clear()")
  end

  test "the start page has no back button" do
    visit root_path

    assert_selector "header a", text: "Settings"
    assert_no_selector "header a", text: "MVOT"
    assert_no_selector ".back-button"
  end

  test "a page opened directly leads to its work, and the work to the works list" do
    visit edit_line_path(@line)
    back_button(@work.name).click

    assert_current_path work_lines_path(@work, chapter: 1)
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
    tab = window_opened_by { find("header a", text: "Settings").click(key) }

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
      find("#line-#{line.id} [data-action*=manualDecompose]").click
      assert_selector "#line-#{line.id} [data-line-card-target=decomp]"
    end

    assert_equal length, page.evaluate_script("history.length")
    back_button("Works").click
    assert_current_path root_path
  end

  private

  def back_button(label) = find(".back-button", text: label, exact_text: true)
end
