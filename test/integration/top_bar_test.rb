require "test_helper"

class TopBarTest < ActionDispatch::IntegrationTest
  setup do
    line = lines(:one)
    @pages = [ root_path, about_path, settings_path, work_path(line.work), work_lines_path(line.work), line_path(line),
               line_readings_path(line), manuscript_path(manuscripts(:vijnanabhairava_manuscript)), analyze_sanskrit_fragments_path(paragraphs: [ sanskrit_fragments(:one).text ]),
               translation_works_path, admin_versions_path ]
  end

  test "the button for the theme is the last one, after Settings" do
    @pages.each do |path|
      get path

      assert_response :success, path
      assert_select ".header-right > a[href=?] + button[aria-label='Switch theme'][title='Switch theme']:last-child", settings_path, { count: 1 }, path
    end
  end

  test "no page has a footer" do
    @pages.each do |path|
      get path

      assert_response :success, path
      assert_select "footer", { count: 0 }, path
    end
  end
end
