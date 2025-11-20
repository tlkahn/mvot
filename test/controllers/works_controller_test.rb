require "test_helper"

class WorksControllerTest < ActionDispatch::IntegrationTest
  setup do
    @work = works(:one)
  end

  test "should export work as LaTeX" do
    get export_latex_work_path(@work)
    assert_response :success
    assert_equal "application/x-tex", response.content_type
    assert_match /\\documentclass/, response.body
    assert_match /\\begin\{document\}/, response.body
    assert_match /\\beginnumbering/, response.body
    assert_match /\\endnumbering/, response.body
    assert_match /\\end\{document\}/, response.body
  end

  test "should export work with custom options" do
    get export_latex_work_path(@work), params: {
      script: "devanagari",
      include_apparatus: "false"
    }
    assert_response :success
    assert_equal "application/x-tex", response.content_type
  end
end
