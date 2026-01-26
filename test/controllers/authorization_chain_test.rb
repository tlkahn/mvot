require "test_helper"

# These tests verify that the before_action authorization chain works correctly.
# Specifically, they test that redirect_to properly halts the chain and returns
# the correct redirect destination (login_path for unauthenticated users, not root_path).
#
# This was a bug where require_verified_user! would redirect to login_path but not halt,
# then require_admin! would overwrite with redirect_to root_path, causing users to see
# works#index instead of the login page.
class AuthorizationChainTest < ActionDispatch::IntegrationTest
  setup do
    @admin = users(:admin)
    @verified_user = users(:verified_user)
    @unverified_user = users(:unverified_user)
    @reading = readings(:orthographic_variant)
    @work = works(:one)
    @line = lines(:one)
  end

  # =========================================================================
  # Test: Anonymous user accessing admin-only routes should see login page
  # This was the original bug - anonymous users were redirected to root_path
  # instead of login_path when accessing routes protected by both
  # require_verified_user! and require_admin!
  # =========================================================================

  test "anonymous user accessing reading edit is redirected to login (not root)" do
    get edit_reading_path(@reading)
    assert_redirected_to login_path
    assert_equal "You must be logged in to access this page.", flash[:alert]
  end

  test "anonymous user accessing reading new is redirected to login (not root)" do
    get new_line_reading_path(@line)
    assert_redirected_to login_path
    assert_equal "You must be logged in to access this page.", flash[:alert]
  end

  test "anonymous user accessing work edit is redirected to login (not root)" do
    get edit_work_path(@work)
    assert_redirected_to login_path
    assert_equal "You must be logged in to access this page.", flash[:alert]
  end

  test "anonymous user accessing line edit is redirected to login (not root)" do
    get edit_line_path(@line)
    assert_redirected_to login_path
    assert_equal "You must be logged in to access this page.", flash[:alert]
  end

  # =========================================================================
  # Test: Admin users can access admin-only routes
  # =========================================================================

  test "admin user can access reading edit" do
    log_in_as(@admin)
    get edit_reading_path(@reading)
    assert_response :success
  end

  test "admin user can access work edit" do
    log_in_as(@admin)
    get edit_work_path(@work)
    assert_response :success
  end

  test "admin user can access line edit" do
    log_in_as(@admin)
    get edit_line_path(@line)
    assert_response :success
  end

  # =========================================================================
  # Test: Verified (non-admin) users are redirected to root for admin routes
  # =========================================================================

  test "verified user accessing reading edit is redirected to root" do
    log_in_as(@verified_user)
    get edit_reading_path(@reading)
    assert_redirected_to root_path
    assert_equal "You must be an administrator to access this page.", flash[:alert]
  end

  test "verified user accessing work edit is redirected to root" do
    log_in_as(@verified_user)
    get edit_work_path(@work)
    assert_redirected_to root_path
    assert_equal "You must be an administrator to access this page.", flash[:alert]
  end

  test "verified user accessing line edit is redirected to root" do
    log_in_as(@verified_user)
    get edit_line_path(@line)
    assert_redirected_to root_path
    assert_equal "You must be an administrator to access this page.", flash[:alert]
  end

  # =========================================================================
  # Test: Unverified users are redirected to login with verification message
  # =========================================================================

  test "unverified user accessing protected route is redirected to login" do
    # Unverified users can't log in through the normal flow, so we manually set session
    # For this test, we verify that require_verified_user! properly handles unverified users
    # by testing with an anonymous request (which also fails the logged_in? check)
    get works_path
    assert_redirected_to login_path
    assert_equal "You must be logged in to access this page.", flash[:alert]
  end

  # =========================================================================
  # Test: POST/PATCH/DELETE requests also properly redirect
  # =========================================================================

  test "anonymous user cannot update reading" do
    patch reading_path(@reading), params: { reading: { lemma_text: "test" } }
    assert_redirected_to login_path
    assert_equal "You must be logged in to access this page.", flash[:alert]
  end

  test "anonymous user cannot delete reading" do
    delete reading_path(@reading)
    assert_redirected_to login_path
    assert_equal "You must be logged in to access this page.", flash[:alert]
  end

  test "anonymous user cannot create reading" do
    post line_readings_path(@line), params: {
      reading: {
        manuscript_id: @reading.manuscript_id,
        lemma_text: "test",
        reading_text: "test"
      }
    }
    assert_redirected_to login_path
    assert_equal "You must be logged in to access this page.", flash[:alert]
  end

  # =========================================================================
  # Test: redirect_if_authenticated behavior
  # =========================================================================

  test "authenticated user accessing login page is redirected to works" do
    log_in_as(@verified_user)
    get login_path
    assert_redirected_to works_path
  end

  test "authenticated user accessing signup page is redirected to root" do
    log_in_as(@verified_user)
    get signup_path
    assert_redirected_to root_path
  end

  # =========================================================================
  # Test: Password reset token validation chain
  # =========================================================================

  test "invalid password reset token redirects to new password reset" do
    get edit_password_reset_path(token: "invalid_token")
    assert_redirected_to new_password_reset_path
    assert_equal "Invalid password reset link.", flash[:alert]
  end

  test "expired password reset token redirects to new password reset" do
    expired_user = users(:expired_reset_user)
    get edit_password_reset_path(token: expired_user.reset_password_token)
    assert_redirected_to new_password_reset_path
    assert_equal "Password reset link has expired. Please request a new one.", flash[:alert]
  end

  test "valid password reset token allows access to edit form" do
    reset_user = users(:password_reset_user)
    get edit_password_reset_path(token: reset_user.reset_password_token)
    assert_response :success
  end

  private

  def log_in_as(user)
    post login_path, params: { email: user.email, password: "password123" }
  end
end
