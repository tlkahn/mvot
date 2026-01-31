class User < ApplicationRecord
  has_secure_password
  has_many :works
  has_many :versions
  has_many :version_comments, dependent: :destroy

  NOTIFICATION_PREFERENCES = %w[immediate daily_digest weekly_digest none].freeze

  enum :role, { guest: 0, verified: 1, premium_user: 2, admin: 3 }, default: :guest

  validates :email, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password, length: { minimum: 6 }, if: -> { password.present? }
  validates :edit_notification_preference, inclusion: { in: NOTIFICATION_PREFERENCES }, allow_nil: true

  scope :admins_wanting_immediate_notifications, -> {
    admin.where(edit_notification_preference: "immediate")
  }

  scope :admins_wanting_daily_digest, -> {
    admin.where(edit_notification_preference: "daily_digest")
  }

  scope :admins_wanting_weekly_digest, -> {
    admin.where(edit_notification_preference: "weekly_digest")
  }

  normalizes :email, with: ->(email) { email.strip.downcase }

  # Password reset methods
  def generate_password_reset_token!
    self.reset_password_token = SecureRandom.urlsafe_base64(32)
    self.reset_password_sent_at = Time.current
    save!(validate: false)
  end

  def password_reset_expired?
    reset_password_sent_at.nil? || reset_password_sent_at < 2.hours.ago
  end

  # Email verification methods
  def generate_email_verification_token!
    self.email_verification_token = SecureRandom.urlsafe_base64(32)
    self.email_verification_sent_at = Time.current
    save!(validate: false)
  end

  def email_verification_expired?
    email_verification_sent_at.nil? || email_verification_sent_at < 24.hours.ago
  end

  def verify_email!
    update!(email_verified: true, email_verification_token: nil)
  end
end
