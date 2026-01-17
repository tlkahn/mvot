require "test_helper"

class UserMailerTest < ActionMailer::TestCase
  setup do
    @unverified_user = users(:unverified_user)
    @password_reset_user = users(:password_reset_user)
  end

  # === Email Verification ===

  test "email_verification sends to correct recipient" do
    email = UserMailer.email_verification(@unverified_user)

    assert_emails 1 do
      email.deliver_now
    end

    assert_equal [ @unverified_user.email ], email.to
    assert_equal [ "noreply@mvot.app" ], email.from
    assert_equal "Verify your email address", email.subject
  end

  test "email_verification contains verification link" do
    email = UserMailer.email_verification(@unverified_user)

    assert_match @unverified_user.email_verification_token, email.body.encoded
    assert_match "verify", email.body.encoded.downcase
  end

  # === Password Reset ===

  test "password_reset sends to correct recipient" do
    email = UserMailer.password_reset(@password_reset_user)

    assert_emails 1 do
      email.deliver_now
    end

    assert_equal [ @password_reset_user.email ], email.to
    assert_equal [ "noreply@mvot.app" ], email.from
    assert_equal "Reset your password", email.subject
  end

  test "password_reset contains reset link" do
    email = UserMailer.password_reset(@password_reset_user)

    assert_match @password_reset_user.reset_password_token, email.body.encoded
    assert_match "password", email.body.encoded.downcase
  end
end
