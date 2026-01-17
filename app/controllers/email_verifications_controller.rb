class EmailVerificationsController < ApplicationController
  def show
    user = User.find_by(email_verification_token: params[:token])

    if user.nil?
      redirect_to login_path, alert: "Invalid verification link."
    elsif user.email_verification_expired?
      redirect_to login_path, alert: "Verification link has expired. Please request a new one."
    else
      user.verify_email!
      redirect_to login_path, notice: "Email verified successfully! You can now log in."
    end
  end

  def create
    user = User.find_by(email: params[:email]&.strip&.downcase)

    if user&.email_verified?
      redirect_to login_path, alert: "Email is already verified."
    else
      # Send email only if user exists and isn't verified
      if user && !user.email_verified?
        user.generate_email_verification_token!
        log_dev_auth_link("Email Verification Link for #{user.email}", verify_email_url(token: user.email_verification_token))
        UserMailer.email_verification(user).deliver_later
      end
      # Always show success message to prevent email enumeration
      redirect_to login_path, notice: "Verification email sent. Please check your inbox."
    end
  end
end
