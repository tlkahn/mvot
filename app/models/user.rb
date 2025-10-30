class User < ApplicationRecord
  has_secure_password

  enum :role, { guest: 0, verified: 1, premium_user: 2, admin: 3 }, default: :guest

  validates :email, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password, length: { minimum: 6 }, if: -> { password.present? }

  normalizes :email, with: ->(email) { email.strip.downcase }

  def generate_password_reset_token!
    # Generate a cryptographically secure token (32 bytes = 43 characters)
    self.reset_password_token = SecureRandom.urlsafe_base64(32)
    self.reset_password_sent_at = Time.current
    save!(validate: false)
  end

  def password_reset_expired?
    reset_password_sent_at && reset_password_sent_at < 2.hours.ago
  end

  def clear_password_reset!
    update_columns(reset_password_token: nil, reset_password_sent_at: nil)
  end

  def generate_email_verification_token!
    # Generate a cryptographically secure token (32 bytes = 43 characters)
    self.email_verification_token = SecureRandom.urlsafe_base64(32)
    self.email_verification_sent_at = Time.current
    save!(validate: false)
  end

  def verify_email!
    update!(email_verified: true, email_verification_token: nil, email_verification_sent_at: nil, role: :verified)
  end

  def email_verification_expired?
    email_verification_sent_at && email_verification_sent_at < 24.hours.ago
  end
end
