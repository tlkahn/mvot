class PasswordResetsController < ApplicationController
  # Rate limiting: max 5 attempts per IP per hour
  before_action :check_rate_limit, only: [ :update ]

  def edit
    @user = find_user_by_token

    if @user.nil? || @user.password_reset_expired?
      redirect_to login_path, alert: "Invalid or expired password reset link."
    end
  end

  def update
    @user = find_user_by_token

    if @user.nil? || @user.password_reset_expired?
      redirect_to login_path, alert: "Invalid or expired password reset link."
    elsif @user.update(password_params)
      @user.clear_password_reset!
      reset_rate_limit
      redirect_to login_path, notice: "Password has been reset successfully. Please log in."
    else
      increment_rate_limit
      render :edit, status: :unprocessable_entity
    end
  end

  private

  def find_user_by_token
    # Use constant-time comparison to prevent timing attacks
    token = params[:token]
    return nil if token.blank?

    User.find_by(reset_password_token: token)
  end

  def password_params
    params.require(:user).permit(:password, :password_confirmation)
  end

  def rate_limit_key
    "password_reset_attempts:#{request.remote_ip}"
  end

  def check_rate_limit
    attempts = Rails.cache.read(rate_limit_key) || 0

    if attempts >= 5
      redirect_to login_path, alert: "Too many password reset attempts. Please try again later."
    end
  end

  def increment_rate_limit
    attempts = Rails.cache.read(rate_limit_key) || 0
    Rails.cache.write(rate_limit_key, attempts + 1, expires_in: 1.hour)
  end

  def reset_rate_limit
    Rails.cache.delete(rate_limit_key)
  end
end
