require "test_helper"

class EmailVerificationsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @unverified_user = users(:unverified_user)
    @expired_verification_user = users(:expired_verification_user)
  end

  # === GET /verify_email/:token ===

  test "should verify email with valid token" do
    assert_not @unverified_user.email_verified?

    get verify_email_path(token: @unverified_user.email_verification_token)

    assert_redirected_to login_path
    assert_equal "Email verified successfully! You can now log in.", flash[:notice]

    @unverified_user.reload
    assert @unverified_user.email_verified?
    assert_nil @unverified_user.email_verification_token
  end

  test "should reject expired token" do
    get verify_email_path(token: @expired_verification_user.email_verification_token)

    assert_redirected_to login_path
    assert_equal "Verification link has expired. Please request a new one.", flash[:alert]

    @expired_verification_user.reload
    assert_not @expired_verification_user.email_verified?
  end

  test "should reject invalid token" do
    get verify_email_path(token: "invalid_token")

    assert_redirected_to login_path
    assert_equal "Invalid verification link.", flash[:alert]
  end

  # === POST /resend_verification ===

  test "should resend verification email" do
    assert_emails 1 do
      post resend_verification_path, params: { email: @unverified_user.email }
    end

    assert_redirected_to login_path
    assert_equal "Verification email sent. Please check your inbox.", flash[:notice]

    @unverified_user.reload
    assert_not_nil @unverified_user.email_verification_token
  end

  test "should not resend to already verified user" do
    verified_user = users(:verified_user)

    assert_no_emails do
      post resend_verification_path, params: { email: verified_user.email }
    end

    assert_redirected_to login_path
    assert_equal "Email is already verified.", flash[:alert]
  end

  test "should handle nonexistent email gracefully" do
    assert_no_emails do
      post resend_verification_path, params: { email: "nonexistent@example.com" }
    end

    # Security: don't reveal whether email exists
    assert_redirected_to login_path
    assert_equal "Verification email sent. Please check your inbox.", flash[:notice]
  end
end
