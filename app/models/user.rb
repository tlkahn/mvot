class User < ApplicationRecord
  has_secure_password

  enum :role, { guest: 0, premium_user: 1, admin: 2 }, default: :guest

  validates :email, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password, length: { minimum: 6 }, if: -> { password.present? }

  normalizes :email, with: ->(email) { email.strip.downcase }
end
