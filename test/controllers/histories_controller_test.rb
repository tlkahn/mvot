require "test_helper"

class HistoriesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @line = lines(:one)
  end

  # === Line History ===

  test "can view line history" do
    get line_history_path(@line)
    assert_response :success
  end

  test "line history displays version timeline" do
    # Create a version for the line
    @line.update!(iast: "updated iast")

    get line_history_path(@line)
    assert_response :success
    assert_select ".history-timeline"
  end

  test "redirects when line not found" do
    get line_history_path(line_id: 99999)
    assert_redirected_to root_path
    assert_equal "Record not found.", flash[:alert]
  end

  test "links to the version details" do
    @line.update!(iast: "test update")

    get line_history_path(@line)
    assert_response :success
    assert_select ".timeline-footer a[title='View details']"
  end
end
