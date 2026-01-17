require "test_helper"

class UserTest < ActiveSupport::TestCase
  # === Validations ===

  test "valid user with all required attributes" do
    user = User.new(email: "test@example.com", password: "password123")
    assert user.valid?
  end

  test "invalid without email" do
    user = User.new(password: "password123")
    assert_not user.valid?
    assert_includes user.errors[:email], "can't be blank"
  end

  test "invalid with duplicate email" do
    user = User.new(email: users(:admin).email, password: "password123")
    assert_not user.valid?
    assert_includes user.errors[:email], "has already been taken"
  end

  test "invalid with badly formatted email" do
    user = User.new(email: "invalid-email", password: "password123")
    assert_not user.valid?
    assert_includes user.errors[:email], "is invalid"
  end

  test "invalid with password too short" do
    user = User.new(email: "test@example.com", password: "12345")
    assert_not user.valid?
    assert_includes user.errors[:password], "is too short (minimum is 6 characters)"
  end

  test "valid with minimum password length" do
    user = User.new(email: "test@example.com", password: "123456")
    assert user.valid?
  end

  # === Email Normalization ===

  test "normalizes email to lowercase" do
    user = User.new(email: "TEST@EXAMPLE.COM", password: "password123")
    user.valid?
    assert_equal "test@example.com", user.email
  end

  test "strips whitespace from email" do
    user = User.new(email: "  test@example.com  ", password: "password123")
    user.valid?
    assert_equal "test@example.com", user.email
  end

  # === Roles ===

  test "default role is guest" do
    user = User.new(email: "test@example.com", password: "password123")
    assert_equal "guest", user.role
  end

  test "can set role to verified" do
    user = User.new(email: "test@example.com", password: "password123", role: :verified)
    assert user.verified?
  end

  test "can set role to premium_user" do
    user = User.new(email: "test@example.com", password: "password123", role: :premium_user)
    assert user.premium_user?
  end

  test "can set role to admin" do
    user = User.new(email: "test@example.com", password: "password123", role: :admin)
    assert user.admin?
  end

  # === Password Reset ===

  test "generate_password_reset_token! sets token and timestamp" do
    user = users(:verified_user)
    assert_nil user.reset_password_token
    assert_nil user.reset_password_sent_at

    user.generate_password_reset_token!

    assert_not_nil user.reset_password_token
    assert_not_nil user.reset_password_sent_at
    assert user.reset_password_token.length >= 32
  end

  test "password_reset_expired? returns false for fresh token" do
    user = users(:password_reset_user)
    assert_not user.password_reset_expired?
  end

  test "password_reset_expired? returns true for old token" do
    user = users(:expired_reset_user)
    assert user.password_reset_expired?
  end

  test "password_reset_expired? returns true when no token sent" do
    user = users(:verified_user)
    assert user.password_reset_expired?
  end

  # === Email Verification ===

  test "generate_email_verification_token! sets token and timestamp" do
    user = users(:verified_user)
    user.email_verification_token = nil
    user.email_verification_sent_at = nil
    user.save!

    user.generate_email_verification_token!

    assert_not_nil user.email_verification_token
    assert_not_nil user.email_verification_sent_at
    assert user.email_verification_token.length >= 32
  end

  test "email_verification_expired? returns false for fresh token" do
    user = users(:unverified_user)
    assert_not user.email_verification_expired?
  end

  test "email_verification_expired? returns true for old token" do
    user = users(:expired_verification_user)
    assert user.email_verification_expired?
  end

  test "email_verification_expired? returns true when no token sent" do
    user = users(:verified_user)
    user.email_verification_sent_at = nil
    assert user.email_verification_expired?
  end

  test "verify_email! sets email_verified and clears token" do
    user = users(:unverified_user)
    assert_not user.email_verified?
    assert_not_nil user.email_verification_token

    user.verify_email!

    assert user.email_verified?
    assert_nil user.email_verification_token
  end

  # === Authentication ===

  test "authenticates with correct password" do
    user = users(:admin)
    assert user.authenticate("password123")
  end

  test "rejects incorrect password" do
    user = users(:admin)
    assert_not user.authenticate("wrong_password")
  end
end
