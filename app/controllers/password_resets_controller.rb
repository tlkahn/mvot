class PasswordResetsController < ApplicationController
  before_action :find_user_by_token, only: [ :edit, :update ]

  def new
  end

  def create
    user = User.find_by(email: params[:email]&.strip&.downcase)

    if user
      user.generate_password_reset_token!
      log_dev_auth_link("Password Reset Link for #{user.email}", edit_password_reset_url(token: user.reset_password_token))
      UserMailer.password_reset(user).deliver_later
    end

    # Always show success message to prevent email enumeration
    redirect_to login_path, notice: "Password reset instructions sent to your email."
  end

  def edit
    # @user set by before_action
  end

  def update
    if params[:password] != params[:password_confirmation]
      flash.now[:alert] = "Passwords do not match."
      render :edit, status: :unprocessable_entity
      return
    end

    if params[:password].to_s.length < 6
      flash.now[:alert] = "Password is too short (minimum is 6 characters)."
      render :edit, status: :unprocessable_entity
      return
    end

    @user.password = params[:password]
    @user.reset_password_token = nil
    @user.reset_password_sent_at = nil

    if @user.save
      redirect_to login_path, notice: "Password has been reset. You can now log in with your new password."
    else
      flash.now[:alert] = @user.errors.full_messages.join(", ")
      render :edit, status: :unprocessable_entity
    end
  end

  private

  def find_user_by_token
    @user = User.find_by(reset_password_token: params[:token])

    if @user.nil?
      redirect_to new_password_reset_path, alert: "Invalid password reset link." and return
    elsif @user.password_reset_expired?
      redirect_to new_password_reset_path, alert: "Password reset link has expired. Please request a new one." and return
    end
  end
end
