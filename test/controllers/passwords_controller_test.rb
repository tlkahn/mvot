require "test_helper"

class PasswordsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @verified_user = users(:verified_user)
  end

  # === Authentication Required ===

  test "should redirect to login when not authenticated" do
    get password_path
    assert_redirected_to login_path
    assert_equal "You must be logged in to access this page.", flash[:alert]
  end

  test "should require login to update password" do
    patch password_path, params: {
      current_password: "password123",
      password: "newpassword123",
      password_confirmation: "newpassword123"
    }
    assert_redirected_to login_path
  end

  # === GET /password (edit) ===

  test "should get password change page when logged in" do
    log_in_as(@verified_user)
    get password_path
    assert_response :success
    assert_select "form"
    assert_select "input[name='current_password']"
    assert_select "input[name='password']"
    assert_select "input[name='password_confirmation']"
  end

  # === PATCH /password ===

  test "should change password with correct current password" do
    log_in_as(@verified_user)

    patch password_path, params: {
      current_password: "password123",
      password: "newpassword123",
      password_confirmation: "newpassword123"
    }

    assert_redirected_to works_path
    assert_equal "Password updated successfully.", flash[:notice]

    @verified_user.reload
    assert @verified_user.authenticate("newpassword123")
  end

  test "should reject incorrect current password" do
    log_in_as(@verified_user)

    patch password_path, params: {
      current_password: "wrongpassword",
      password: "newpassword123",
      password_confirmation: "newpassword123"
    }

    assert_response :unprocessable_entity
    assert_select "form" # Should re-render form

    @verified_user.reload
    assert @verified_user.authenticate("password123") # Original password still works
  end

  test "should reject password mismatch" do
    log_in_as(@verified_user)

    patch password_path, params: {
      current_password: "password123",
      password: "newpassword123",
      password_confirmation: "differentpassword"
    }

    assert_response :unprocessable_entity

    @verified_user.reload
    assert @verified_user.authenticate("password123") # Original password still works
  end

  test "should reject short new password" do
    log_in_as(@verified_user)

    patch password_path, params: {
      current_password: "password123",
      password: "123",
      password_confirmation: "123"
    }

    assert_response :unprocessable_entity

    @verified_user.reload
    assert @verified_user.authenticate("password123") # Original password still works
  end

  private

  def log_in_as(user)
    post login_path, params: { email: user.email, password: "password123" }
  end
end
