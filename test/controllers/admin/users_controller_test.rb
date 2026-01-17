require "test_helper"

module Admin
  class UsersControllerTest < ActionDispatch::IntegrationTest
    setup do
      @admin = users(:admin)
      @verified_user = users(:verified_user)
    end

    # === Authorization ===

    test "anonymous cannot access users index" do
      get admin_users_path
      assert_redirected_to root_path
      assert_equal "You must be an administrator to access this page.", flash[:alert]
    end

    test "verified user cannot access users index" do
      log_in_as(@verified_user)
      get admin_users_path
      assert_redirected_to root_path
    end

    test "admin can access users index" do
      log_in_as(@admin)
      get admin_users_path
      assert_response :success
    end

    # === Index ===

    test "admin can view all users" do
      log_in_as(@admin)
      get admin_users_path
      assert_response :success
      assert_select "table"
    end

    # === Edit ===

    test "admin can access edit user form" do
      log_in_as(@admin)
      get edit_admin_user_path(@verified_user)
      assert_response :success
      assert_select "form"
    end

    test "non-admin cannot access edit user form" do
      log_in_as(@verified_user)
      get edit_admin_user_path(@verified_user)
      assert_redirected_to root_path
    end

    # === Update ===

    test "admin can update user role" do
      log_in_as(@admin)
      patch admin_user_path(@verified_user), params: { user: { role: "premium_user" } }
      assert_redirected_to admin_users_path
      @verified_user.reload
      assert @verified_user.premium_user?
    end

    test "admin can verify user email" do
      unverified = users(:unverified_user)
      log_in_as(@admin)
      patch admin_user_path(unverified), params: { user: { email_verified: true } }
      assert_redirected_to admin_users_path
      unverified.reload
      assert unverified.email_verified?
    end

    # === Reset Password ===

    test "admin can trigger password reset for user" do
      log_in_as(@admin)
      assert_emails 1 do
        post reset_password_admin_user_path(@verified_user)
      end
      assert_redirected_to admin_users_path
      assert_equal "Password reset email sent to #{@verified_user.email}.", flash[:notice]

      @verified_user.reload
      assert_not_nil @verified_user.reset_password_token
    end

    private

    def log_in_as(user)
      post login_path, params: { email: user.email, password: "password123" }
    end
  end
end
