require "test_helper"

class HistoriesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @line = lines(:one)
    @item = items(:one)
    @reading = readings(:one)
    @admin = users(:admin)
  end

  # === Line History ===

  test "can view line history" do
    get line_history_path(@line)
    assert_response :success
  end

  test "line history displays version timeline" do
    # Create a version for the line
    Thread.current[:version_user] = @admin
    @line.update!(iast: "updated iast")
    Thread.current[:version_user] = nil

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

  # === Admin Features ===

  test "admin can see view details link" do
    log_in_as(@admin)
    Thread.current[:version_user] = @admin
    @line.update!(iast: "test update")
    Thread.current[:version_user] = nil

    get line_history_path(@line)
    assert_response :success
    assert_select ".timeline-footer a", text: "View details"
  end

  test "non-admin does not see view details link" do
    # Not logged in
    Thread.current[:version_user] = @admin
    @line.update!(iast: "test update")
    Thread.current[:version_user] = nil

    get line_history_path(@line)
    assert_response :success
    assert_select ".timeline-footer a", count: 0
  end

  private

  def log_in_as(user)
    post login_path, params: { email: user.email, password: "password123" }
  end
end
