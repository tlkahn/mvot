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

  # === Text Order Tests ===

  test "the line list shows an added line at its position, with and without a chapter" do
    first, heading, second = lines_with_heading
    log_in_as(@verified_user)

    [ {}, { chapter: 1 } ].each do |params|
      get work_lines_path(first.work, params)
      assert_equal [ first, heading, second ].map { |line| "line-#{line.id}" }, css_select(".line-card").map { |card| card["id"] }
    end
  end

  test "previous and next on the line page follow the text order and stay within the work" do
    first, heading, second = lines_with_heading
    log_in_as(@verified_user)

    { first => [ nil, heading ], heading => [ first, second ], second => [ heading, nil ] }.each do |line, neighbours|
      get line_path(line)
      links = %w[Previous Next].map { |text| css_select(".edit-actions a").find { |a| a.text == text }&.[]("href") }
      assert_equal neighbours.map { |neighbour| neighbour && line_path(neighbour) }, links
    end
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

  # The job can finish before the response arrives. The response must not overwrite its result.
  test "starting an analysis leaves the page to the job" do
    log_in_as(users(:admin))
    LineAnalysisJob.expects(:perform_later).with(@line.id, force: true)

    post ingest_line_path(@line, force: true), as: :turbo_stream

    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_empty response.body.strip
  end

  private

  # Two lines of a work and a heading that was added later between them. Lines of another work have the ids around them.
  def lines_with_heading
    work, other = %w[order other].map { |name| Work.create!(name: name, slug: name) }
    other.lines.create!(raw_line: "ga")
    first, second = %w[ka kha].map.with_index(1) { |text, verse| work.lines.create!(raw_line: text, locus: "VBT 1.#{verse}") }
    other.lines.create!(raw_line: "gha")
    heading = work.lines.create!(raw_line: "uvāca", locus: "VBT 1.2", position: first.id + 0.5)
    other.lines.create!(raw_line: "ṅa")
    [ first, heading, second ]
  end

  def log_in_as(user)
    post login_path, params: { email: user.email, password: "password123" }
  end
end
