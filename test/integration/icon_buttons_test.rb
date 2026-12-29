require "test_helper"

# Actions in lists and at the top of pages are icons with a tooltip and a label.
class IconButtonsTest < ActionDispatch::IntegrationTest
  setup do
    @work = works(:one)
    @previous, @line, @next = @work.lines.in_text_order.first(3)
    @reading = readings(:one)
    @manuscript = manuscripts(:vijnanabhairava_manuscript)
    @version = versions(:old_version)
  end

  test "readings" do
    get line_readings_path(@line)
    assert_icon_buttons [ "New Reading", "Previous: #{@previous.locus}", "Next: #{@next.locus}" ], ".readings-actions"

    get line_readings_path(@reading.line)
    row = "#variant-row-test_lemma-test_reading"
    assert_icon_buttons [ "Edit reading" ], "#{row} .siglum-actions"
    assert_icon_buttons [ "Edit editorial notes" ], "#{row} .reading-editorial-notes"
    assert_icon_buttons [ "Mark as editor's adopted reading" ], "#{row} .reading-adopt"

    get reading_path(@reading)
    assert_icon_buttons [ "Edit", "Delete" ], ".reading-actions"
  end

  test "an adopted reading" do
    post adopt_variant_line_path(@reading.line, lemma_text: @reading.lemma_text, reading_text: @reading.reading_text)
    get line_readings_path(@reading.line)

    assert_icon_buttons [ "Remove as editor's choice" ], ".adopted-variant .reading-adopt"
  end

  test "the manuscript viewer" do
    get line_readings_path(@reading.line)

    assert_select "button[title='View Manuscript'][aria-label='View Manuscript'].tool-btn svg.icon"
  end

  test "manuscripts" do
    get work_manuscripts_path(@work)
    assert_icon_buttons [ "New Manuscript" ], ".header-actions"
    assert_icon_buttons [ "View", "Edit" ], ".manuscript-card:first-child .manuscript-actions"

    get manuscript_path(@manuscript)
    assert_icon_buttons [ "Edit", "Delete" ], ".header-actions"

    get readings_manuscript_path(@manuscript)
    assert_icon_buttons [ "View", "Edit" ], "tbody tr:first-child .action-links"
  end

  test "versions and their comments" do
    get admin_versions_path
    assert_icon_buttons [ "View" ], "tbody tr:first-child .version-actions"

    get admin_version_path(@version)
    assert_icon_buttons [ "Edit", "Delete" ], ".comment-item:first-child .comment-actions"

    delete admin_version_path(@version)
    get trash_admin_versions_path
    assert_icon_buttons [ "View", "Restore", "Delete" ], "tbody tr:first-child .version-actions"
  end

  test "the history and the page of a line" do
    get line_history_path(lines(:one))
    assert_icon_buttons [ "View details" ], ".timeline-item:first-child .timeline-footer"

    get line_path(@line)
    assert_icon_buttons [ "Edit line", "Previous", "Next" ], ".edit-actions"
  end

  test "no button or link on these pages is without a name" do
    delete admin_version_path(versions(:item_create))
    paths = [ line_readings_path(@reading.line), reading_path(@reading), work_manuscripts_path(@work), manuscript_path(@manuscript),
              readings_manuscript_path(@manuscript), admin_versions_path, admin_version_path(@version), trash_admin_versions_path,
              line_history_path(lines(:one)), line_path(@line), work_lines_path(@work), sanskrit_fragments_path(ids: [ 0 ]) ]

    paths.each do |path|
      get path
      assert_response :success, path
      controls = css_select("a, button").reject { |control| control["title"] == "Open in Skim" }
      without = controls.select { |control| control.text.blank? && (control["title"].blank? || control["aria-label"].blank?) }

      assert_operator controls.size, :>, 5, path
      assert_empty without.map(&:to_html), path
    end
  end
end
