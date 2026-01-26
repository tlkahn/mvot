class RegistrationsController < ApplicationController
  before_action :redirect_if_authenticated

  def new
    @user = User.new
  end

  def create
    @user = User.new(user_params)

    if @user.save
      @user.generate_email_verification_token!
      log_dev_auth_link("Email Verification Link for #{@user.email}", verify_email_url(token: @user.email_verification_token))
      UserMailer.email_verification(@user).deliver_later
      redirect_to root_path, notice: "Account created! Please check your email to verify your account."
    else
      render :new, status: :unprocessable_entity
    end
  end

  private

  def user_params
    params.require(:user).permit(:email, :password, :password_confirmation)
  end

  def redirect_if_authenticated
    redirect_to root_path and return if current_user
  end
end
