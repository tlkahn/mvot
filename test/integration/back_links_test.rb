require "test_helper"

# The back button in the header is the only way back: pages have no Back or Cancel links of their own
class BackLinksTest < ActionDispatch::IntegrationTest
  setup do
    @work = works(:one)
    @line = lines(:one)
    @reading = readings(:one)
    @manuscript = manuscripts(:vijnanabhairava_manuscript)
    @item = items(:one)
    @version = versions(:unreviewed_line_update)
  end

  test "no page has a Back link of its own" do
    pages = [
      work_path(@work), new_work_path, edit_work_path(@work), edit_all_works_path, export_pdf_work_path(@work),
      line_path(@line), new_work_line_path(@work), line_history_path(@line),
      reading_path(@reading),
      work_manuscripts_path(@work), manuscript_path(@manuscript), readings_manuscript_path(@manuscript),
      item_path(@item), new_item_path, edit_item_path(@item), new_original_path, edit_original_path(originals(:one)),
      translation_works_path, translation_work_path(translation_works(:one)),
      admin_version_path(@version), trash_admin_versions_path
    ]
    pages.each do |path|
      get path
      assert_no_back_link path
    end

    @version.discard
    get admin_version_path(@version)
    assert_no_back_link "discarded version"

    post admin_markdown_imports_path, params: { markdown_text: "### Work\n\nverse // 1.1", dry_run: "1" }
    assert_no_back_link "import preview"
  end

  test "no form that is a page of its own has a Cancel link" do
    [ new_line_reading_path(@line), edit_reading_path(@reading), edit_line_path(@line), new_work_line_path(@work),
      new_work_manuscript_path(@work), edit_manuscript_path(@manuscript),
      new_translation_work_path, edit_translation_work_path(translation_works(:one)), new_admin_markdown_import_path ].each do |path|
      get path
      assert_response :success, path
      assert_select "form", { minimum: 1 }, path
      assert_select "a", { text: "Cancel", count: 0 }, path
      assert_select "[onclick*='history.back']", { count: 0 }, path
    end
  end

  test "the editors inside a page keep their Cancel button, which only closes the editor" do
    { line_path(@line) => %w[iast-editor translation-editor], line_readings_path(@reading.line) => %w[editorial-notes-editor] }.each do |path, editors|
      get path
      editors.each { |editor| assert_select "button[data-action*='#{editor}#cancel']", { text: "Cancel", minimum: 1 }, "#{path} #{editor}" }
    end
  end

  private

  # Outside the header
  def assert_no_back_link(page)
    assert_response :success, page
    links = css_select("a, .btn").select { |link| link.ancestors("header.site-header").empty? && link.text.strip.match?(/\A(← )?Back\b/) }
    assert_empty links.map { |link| link.text.strip }, page
  end
end
