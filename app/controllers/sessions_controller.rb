class SessionsController < ApplicationController
  before_action :redirect_if_authenticated, only: [ :new, :create ]

  def new
  end

  def create
    email = params[:email].to_s.strip.downcase
    user = User.find_by(email: email)

    if user&.authenticate(params[:password])
      if user.email_verified?
        session[:user_id] = user.id
        redirect_to works_path, notice: "Logged in successfully."
      else
        @unverified_email = email
        flash.now[:alert] = "Please verify your email address before logging in."
        render :new, status: :unprocessable_entity
      end
    else
      flash.now[:alert] = "Invalid email or password."
      render :new, status: :unprocessable_entity
    end
  end

  def destroy
    session[:user_id] = nil
    redirect_to login_path, notice: "Logged out successfully."
  end

  private

  def redirect_if_authenticated
    redirect_to works_path and return if current_user
  end
end
