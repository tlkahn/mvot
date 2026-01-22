require "test_helper"

class SessionsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @verified_user = users(:verified_user)
    @unverified_user = users(:unverified_user)
  end

  # === Root Path ===

  test "root path should render login page for anonymous users" do
    get root_path
    assert_response :success
    assert_select "form"
    assert_select "input[name='email']"
    assert_select "input[name='password']"
  end

  test "root path should redirect to works for logged in users" do
    post login_path, params: { email: @verified_user.email, password: "password123" }
    get root_path
    assert_redirected_to works_path
  end

  # === GET /login ===

  test "should get login page" do
    get login_path
    assert_response :success
    assert_select "form"
    assert_select "input[name='email']"
    assert_select "input[name='password']"
  end

  test "should redirect to works if already logged in" do
    post login_path, params: { email: @verified_user.email, password: "password123" }
    get login_path
    assert_redirected_to works_path
  end

  # === POST /login ===

  test "should login with valid credentials" do
    post login_path, params: { email: @verified_user.email, password: "password123" }
    assert_redirected_to works_path
    assert_equal @verified_user.id, session[:user_id]
    assert_equal "Logged in successfully.", flash[:notice]
  end

  test "should not login with invalid email" do
    post login_path, params: { email: "nonexistent@example.com", password: "password123" }
    assert_response :unprocessable_entity
    assert_nil session[:user_id]
    assert_equal "Invalid email or password.", flash[:alert]
  end

  test "should not login with invalid password" do
    post login_path, params: { email: @verified_user.email, password: "wrongpassword" }
    assert_response :unprocessable_entity
    assert_nil session[:user_id]
    assert_equal "Invalid email or password.", flash[:alert]
  end

  test "should not login with unverified email" do
    post login_path, params: { email: @unverified_user.email, password: "password123" }
    assert_response :unprocessable_entity
    assert_nil session[:user_id]
    assert_equal "Please verify your email address before logging in.", flash[:alert]
  end

  test "should show resend verification button for unverified user" do
    post login_path, params: { email: @unverified_user.email, password: "password123" }
    assert_response :unprocessable_entity
    assert_select ".resend-verification"
    assert_select "form[action='#{resend_verification_path}']"
    assert_select "input[name='email'][value='#{@unverified_user.email}']", visible: :all
  end

  test "should not show resend verification button for invalid credentials" do
    post login_path, params: { email: "nonexistent@example.com", password: "password123" }
    assert_response :unprocessable_entity
    assert_select ".resend-verification", count: 0
  end

  test "should normalize email when logging in" do
    post login_path, params: { email: "  VERIFIED@EXAMPLE.COM  ", password: "password123" }
    assert_redirected_to works_path
    assert_equal @verified_user.id, session[:user_id]
  end

  # === DELETE /logout ===

  test "should logout" do
    post login_path, params: { email: @verified_user.email, password: "password123" }
    assert_equal @verified_user.id, session[:user_id]

    delete logout_path
    assert_redirected_to login_path
    assert_nil session[:user_id]
    assert_equal "Logged out successfully.", flash[:notice]
  end

  test "should redirect to login when logging out while not logged in" do
    delete logout_path
    assert_redirected_to login_path
  end
end
