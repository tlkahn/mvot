require "test_helper"

class HistoriesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @line = lines(:one)
    @item = items(:one)
    @reading = readings(:one)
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

  test "line history shows back link" do
    get line_history_path(@line)
    assert_response :success
    assert_select "a.btn", text: "Back"
  end

  # === Item History ===

  test "can view item history" do
    get item_history_path(@item)
    assert_response :success
  end

  test "item history displays correctly" do
    get item_history_path(@item)
    assert_response :success
    assert_select ".history-show"
  end

  # === Reading History ===

  test "can view reading history" do
    get reading_history_path(@reading)
    assert_response :success
  end

  # === Non-existent Records ===

  test "redirects when line not found" do
    get line_history_path(line_id: 99999)
    assert_redirected_to root_path
    assert_equal "Record not found.", flash[:alert]
  end

  test "redirects when item not found" do
    get item_history_path(item_id: 99999)
    assert_redirected_to root_path
    assert_equal "Record not found.", flash[:alert]
  end

  test "redirects when reading not found" do
    get reading_history_path(reading_id: 99999)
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
