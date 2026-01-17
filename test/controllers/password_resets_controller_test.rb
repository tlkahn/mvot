require "test_helper"

class PasswordResetsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @verified_user = users(:verified_user)
    @password_reset_user = users(:password_reset_user)
    @expired_reset_user = users(:expired_reset_user)
  end

  # === GET /password_reset (new) ===

  test "should get password reset request page" do
    get new_password_reset_path
    assert_response :success
    assert_select "form"
    assert_select "input[name='email']"
  end

  # === POST /password_reset (create) ===

  test "should send password reset email" do
    assert_emails 1 do
      post new_password_reset_path, params: { email: @verified_user.email }
    end

    assert_redirected_to login_path
    assert_equal "Password reset instructions sent to your email.", flash[:notice]

    @verified_user.reload
    assert_not_nil @verified_user.reset_password_token
    assert_not_nil @verified_user.reset_password_sent_at
  end

  test "should handle nonexistent email gracefully" do
    assert_no_emails do
      post new_password_reset_path, params: { email: "nonexistent@example.com" }
    end

    # Security: don't reveal whether email exists
    assert_redirected_to login_path
    assert_equal "Password reset instructions sent to your email.", flash[:notice]
  end

  # === GET /password_reset/:token/edit ===

  test "should get password reset form with valid token" do
    get edit_password_reset_path(token: @password_reset_user.reset_password_token)
    assert_response :success
    assert_select "form"
    assert_select "input[name='password']"
    assert_select "input[name='password_confirmation']"
  end

  test "should reject expired token" do
    get edit_password_reset_path(token: @expired_reset_user.reset_password_token)
    assert_redirected_to new_password_reset_path
    assert_equal "Password reset link has expired. Please request a new one.", flash[:alert]
  end

  test "should reject invalid token" do
    get edit_password_reset_path(token: "invalid_token")
    assert_redirected_to new_password_reset_path
    assert_equal "Invalid password reset link.", flash[:alert]
  end

  # === PATCH /password_reset/:token ===

  test "should reset password with valid token" do
    patch edit_password_reset_path(token: @password_reset_user.reset_password_token), params: {
      password: "newpassword123",
      password_confirmation: "newpassword123"
    }

    assert_redirected_to login_path
    assert_equal "Password has been reset. You can now log in with your new password.", flash[:notice]

    @password_reset_user.reload
    assert_nil @password_reset_user.reset_password_token
    assert @password_reset_user.authenticate("newpassword123")
  end

  test "should reject password mismatch" do
    patch edit_password_reset_path(token: @password_reset_user.reset_password_token), params: {
      password: "newpassword123",
      password_confirmation: "differentpassword"
    }

    assert_response :unprocessable_entity
    assert_select "form" # Should re-render form

    @password_reset_user.reload
    assert_not_nil @password_reset_user.reset_password_token
    assert @password_reset_user.authenticate("password123") # Original password still works
  end

  test "should reject short password on reset" do
    patch edit_password_reset_path(token: @password_reset_user.reset_password_token), params: {
      password: "123",
      password_confirmation: "123"
    }

    assert_response :unprocessable_entity

    @password_reset_user.reload
    assert @password_reset_user.authenticate("password123") # Original password still works
  end
end
