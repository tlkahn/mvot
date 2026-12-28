require "test_helper"

class LinesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @line = lines(:one)
    @work = works(:one)
  end

  # === Authentication Tests ===

  test "opens lines index" do
    get work_lines_path(@work)
    assert_response :success
  end

  test "opens line show" do
    get line_path(@line)
    assert_response :success
  end

  # === Export Tests ===

  test "should export line as LaTeX" do
    get export_latex_line_path(@line)
    assert_response :success
    assert_equal "application/x-tex", response.content_type
    assert_match /\\documentclass/, response.body
    assert_match /\\begin\{document\}/, response.body
    assert_match /\\beginnumbering/, response.body
    assert_match /\\endnumbering/, response.body
    assert_match /\\end\{document\}/, response.body
  end

  test "should export line with custom options" do
    get export_latex_line_path(@line), params: {
      script: "devanagari",
      include_apparatus: "false"
    }
    assert_response :success
    assert_equal "application/x-tex", response.content_type
  end
end
