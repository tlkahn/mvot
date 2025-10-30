class EmailVerificationsController < ApplicationController
  def show
    user = User.find_by(email_verification_token: params[:token])

    if user.nil?
      redirect_to login_path, alert: "Invalid verification link."
    elsif user.email_verified?
      redirect_to login_path, notice: "Your email is already verified. Please log in."
    elsif user.email_verification_expired?
      redirect_to login_path, alert: "Verification link has expired. Please sign up again."
    else
      user.verify_email!
      redirect_to login_path, notice: "Email verified successfully! You can now log in."
    end
  end

  def resend
    # For future use - allows users to resend verification email
    user = User.find_by(email: params[:email])

    if user && !user.email_verified?
      user.generate_email_verification_token!
      UserMailer.email_verification(user).deliver_later
      redirect_to login_path, notice: "Verification email has been resent."
    else
      redirect_to login_path, alert: "Unable to resend verification email."
    end
  end
end
