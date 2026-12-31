require "application_system_test_case"

class PageEndTest < ApplicationSystemTestCase
  test "there is space below the content of every page" do
    line, reading, manuscript = lines(:one), readings(:one), manuscripts(:vijnanabhairava_manuscript)
    work, translation = line.work, translation_works(:one)
    SanskritFragment.delete_all # The analyses of the fixtures cannot be shown
    fragment = SanskritFragment.create!(text: "किं वा", devanagari: "किं वा", text_hash: "page end", analysis_data: [])
    pages = [
      root_path, about_path, settings_path, edit_all_works_path,
      work_path(work), edit_work_path(work), export_pdf_work_path(work), work_lines_path(work),
      line_path(line), edit_line_path(line), line_history_path(line), line_readings_path(line), new_line_reading_path(line),
      reading_path(reading), edit_reading_path(reading), item_path(items(:one)), edit_item_path(items(:one)),
      work_manuscripts_path(work), new_work_manuscript_path(work), manuscript_path(manuscript), edit_manuscript_path(manuscript), readings_manuscript_path(manuscript),
      sanskrit_fragments_path, sanskrit_fragment_path(fragment),
      translation_works_path, new_translation_work_path, translation_work_path(translation), edit_translation_work_path(translation),
      admin_versions_path, trash_admin_versions_path, admin_version_path(versions(:old_version))
    ]
    visit about_path
    page.execute_script("localStorage.setItem('meta-state', 'visible')")

    ends_too_early = pages.flat_map do |path|
      visit path
      assert_selector ".site-header"
      [ 1280, 420 ].filter_map do |width|
        resize_to(width)
        space = space_below
        "#{path} at #{width} px: #{space} px" if space < 16
      end
    end
    assert_empty ends_too_early
  end

  test "a verse in a manuscript fills the window and does not scroll" do
    reading = readings(:one)
    visit line_witness_path(reading.line, reading.manuscript)
    assert_selector ".manuscript-view"
    resize_to(1280)

    assert_equal page.evaluate_script("innerHeight"), page.evaluate_script("document.documentElement.scrollHeight")
  end

  private

  # From the lowest text, field or button to the end of the page. A short page fills the window, which would hide a missing space.
  def space_below
    page.evaluate_script(<<~JS)
      (() => {
        document.body.style.minHeight = 0
        const ends = [...document.querySelectorAll("body *")]
          .filter(part => part.checkVisibility() && getComputedStyle(part).position !== "fixed")
          .filter(part => part.matches("input, textarea, select, button, a, img") || [...part.childNodes].some(node => node.nodeType === 3 && node.data.trim()))
          .map(part => part.getBoundingClientRect().bottom)
        return Math.round(document.documentElement.getBoundingClientRect().bottom - Math.max(...ends))
      })()
    JS
  end
end
