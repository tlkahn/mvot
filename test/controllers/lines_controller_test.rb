require "test_helper"

class LinesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @line = lines(:one)
    @work = works(:one)
    @verified_user = users(:verified_user)
  end

  # === Authentication Tests ===

  test "anonymous user is redirected to login from lines index" do
    get work_lines_path(@work)
    assert_redirected_to login_path
  end

  test "anonymous user is redirected to login from line show" do
    get line_path(@line)
    assert_redirected_to login_path
  end

  test "verified user can access lines index" do
    log_in_as(@verified_user)
    get work_lines_path(@work)
    assert_response :success
  end

  test "verified user can access line show" do
    log_in_as(@verified_user)
    get line_path(@line)
    assert_response :success
  end

  # === Export Tests ===

  test "should export line as LaTeX" do
    log_in_as(@verified_user)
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
    log_in_as(@verified_user)
    get export_latex_line_path(@line), params: {
      script: "devanagari",
      include_apparatus: "false"
    }
    assert_response :success
    assert_equal "application/x-tex", response.content_type
  end

  private

  def log_in_as(user)
    post login_path, params: { email: user.email, password: "password123" }
  end
end
