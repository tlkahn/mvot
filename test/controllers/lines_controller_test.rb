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

  # The job can finish before the response arrives. The response must not overwrite its result.
  test "starting an analysis leaves the page to the job" do
    LineAnalysisJob.expects(:perform_later).with(@line.id, force: true)

    post ingest_line_path(@line, force: true), as: :turbo_stream

    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_empty response.body.strip
  end
end
