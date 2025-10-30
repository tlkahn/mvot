class User < ApplicationRecord
  has_secure_password

  enum :role, { guest: 0, premium_user: 1, admin: 2 }, default: :guest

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
end
