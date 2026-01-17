require "test_helper"

class RegistrationsControllerTest < ActionDispatch::IntegrationTest
  # === GET /signup ===

  test "should get signup page" do
    get signup_path
    assert_response :success
    assert_select "form"
    assert_select "input[name='user[email]']"
    assert_select "input[name='user[password]']"
    assert_select "input[name='user[password_confirmation]']"
  end

  test "should redirect to root if already logged in" do
    user = users(:verified_user)
    post login_path, params: { email: user.email, password: "password123" }
    get signup_path
    assert_redirected_to root_path
  end

  # === POST /signup ===

  test "should create user with valid attributes" do
    assert_difference("User.count", 1) do
      post signup_path, params: {
        user: {
          email: "newuser@example.com",
          password: "password123",
          password_confirmation: "password123"
        }
      }
    end

    user = User.find_by(email: "newuser@example.com")
    assert_not_nil user
    assert user.guest?
    assert_not user.email_verified?
    assert_not_nil user.email_verification_token

    assert_redirected_to root_path
    assert_equal "Account created! Please check your email to verify your account.", flash[:notice]
  end

  test "should send verification email on signup" do
    assert_emails 1 do
      post signup_path, params: {
        user: {
          email: "newuser@example.com",
          password: "password123",
          password_confirmation: "password123"
        }
      }
    end
  end

  test "should not create user with invalid email" do
    assert_no_difference("User.count") do
      post signup_path, params: {
        user: {
          email: "invalid-email",
          password: "password123",
          password_confirmation: "password123"
        }
      }
    end

    assert_response :unprocessable_entity
  end

  test "should not create user with short password" do
    assert_no_difference("User.count") do
      post signup_path, params: {
        user: {
          email: "newuser@example.com",
          password: "123",
          password_confirmation: "123"
        }
      }
    end

    assert_response :unprocessable_entity
  end

  test "should not create user with password mismatch" do
    assert_no_difference("User.count") do
      post signup_path, params: {
        user: {
          email: "newuser@example.com",
          password: "password123",
          password_confirmation: "differentpassword"
        }
      }
    end

    assert_response :unprocessable_entity
  end

  test "should not create user with duplicate email" do
    assert_no_difference("User.count") do
      post signup_path, params: {
        user: {
          email: users(:verified_user).email,
          password: "password123",
          password_confirmation: "password123"
        }
      }
    end

    assert_response :unprocessable_entity
  end
end
