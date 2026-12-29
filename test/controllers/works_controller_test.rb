require "test_helper"

class WorksControllerTest < ActionDispatch::IntegrationTest
  setup do
    @work = works(:one)
    @premium_work = works(:premium_work)
    @hidden_work = works(:hidden_work)
    @admin = users(:admin)
    @verified_user = users(:verified_user)
    @premium_user = users(:premium_user)
  end

  # === Export Tests ===

  test "should export work as LaTeX" do
    log_in_as(@verified_user)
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
    log_in_as(@verified_user)
    get export_latex_work_path(@work), params: {
      script: "devanagari",
      include_apparatus: "false"
    }
    assert_response :success
    assert_equal "application/x-tex", response.content_type
  end

  test "the export form names the first and last line of the text, not the lowest and highest id" do
    work = Work.create!(name: "Order", slug: "order")
    first, last = %w[ka kha].map { |text| work.lines.create!(raw_line: text) }
    work.lines.create!(raw_line: "uvāca", position: first.id + 0.5)

    log_in_as(@verified_user)
    get export_pdf_work_path(work)
    assert_select "small", /from ID #{first.id} to ID #{last.id}/
  end

  # === Authentication Wall Tests ===

  test "anonymous user is redirected to login from works index" do
    get works_path
    assert_redirected_to login_path
    assert_equal "You must be logged in to access this page.", flash[:alert]
  end

  test "anonymous user is redirected to login from work show" do
    get work_path(@work)
    assert_redirected_to login_path
    assert_equal "You must be logged in to access this page.", flash[:alert]
  end

  test "unverified user is redirected to login from works index" do
    @unverified_user = users(:unverified_user)
    # Log in directly by setting session (bypass email verification check in controller)
    post login_path, params: { email: @unverified_user.email, password: "password123" }
    # Should not be logged in due to unverified email
    get works_path
    assert_redirected_to login_path
  end

  test "verified user can access works index" do
    log_in_as(@verified_user)
    get works_path
    assert_response :success
    assert_select "a", text: @work.name
  end

  test "verified user can access work show" do
    log_in_as(@verified_user)
    get work_path(@work)
    assert_response :success
  end

  test "admin can access works index" do
    log_in_as(@admin)
    get works_path
    assert_response :success
  end

  test "verified user cannot see hidden works in index" do
    log_in_as(@verified_user)
    get works_path
    assert_response :success
    assert_select "a", text: @hidden_work.name, count: 0
  end

  # === Create Authorization ===

  test "anonymous cannot access new work form" do
    get new_work_path
    assert_redirected_to login_path
    assert_equal "You must be logged in to access this page.", flash[:alert]
  end

  test "verified user cannot access new work form" do
    log_in_as(@verified_user)
    get new_work_path
    assert_redirected_to root_path
  end

  test "admin can access new work form" do
    log_in_as(@admin)
    get new_work_path
    assert_response :success
  end

  test "anonymous cannot create work" do
    assert_no_difference("Work.count") do
      post works_path, params: { work: { name: "New Work", slug: "new-work" } }
    end
    assert_redirected_to login_path
  end

  test "admin can create work" do
    log_in_as(@admin)
    assert_difference("Work.count", 1) do
      post works_path, params: { work: { name: "New Work", slug: "new-work" } }
    end
    assert_redirected_to work_path(Work.last)
  end

  test "created work is assigned to current user" do
    log_in_as(@admin)
    post works_path, params: { work: { name: "My Work", slug: "my-work" } }
    created_work = Work.find_by(slug: "my-work")
    assert_equal @admin, created_work.user
  end

  # === Edit/Update Authorization ===

  test "anonymous cannot access edit work form" do
    get edit_work_path(@work)
    assert_redirected_to login_path
  end

  test "verified user cannot access edit work form" do
    log_in_as(@verified_user)
    get edit_work_path(@work)
    assert_redirected_to root_path
  end

  test "admin can access edit work form" do
    log_in_as(@admin)
    get edit_work_path(@work)
    assert_response :success
  end

  test "anonymous cannot update work" do
    original_name = @work.name
    patch work_path(@work), params: { work: { name: "Changed Name" } }
    assert_redirected_to login_path
    @work.reload
    assert_equal original_name, @work.name
  end

  test "admin can update work" do
    log_in_as(@admin)
    patch work_path(@work), params: { work: { name: "Changed Name" } }
    assert_redirected_to work_path(@work)
    @work.reload
    assert_equal "Changed Name", @work.name
  end

  # === Destroy Authorization ===

  test "anonymous cannot destroy work" do
    assert_no_difference("Work.count") do
      delete work_path(@work)
    end
    assert_redirected_to login_path
  end

  test "verified user cannot destroy work" do
    log_in_as(@verified_user)
    assert_no_difference("Work.count") do
      delete work_path(@work)
    end
    assert_redirected_to root_path
  end

  test "admin can destroy work" do
    log_in_as(@admin)
    # Use premium_work which has no associated lines/lacunae
    assert_difference("Work.count", -1) do
      delete work_path(@premium_work)
    end
    assert_redirected_to works_path
  end

  # === Edit All Authorization ===

  test "anonymous cannot access edit all works" do
    get edit_all_works_path
    assert_redirected_to login_path
  end

  test "admin can access edit all works" do
    log_in_as(@admin)
    get edit_all_works_path
    assert_response :success
  end

  private

  def log_in_as(user)
    post login_path, params: { email: user.email, password: "password123" }
  end
end
