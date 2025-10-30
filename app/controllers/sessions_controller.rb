class SessionsController < ApplicationController
  def new
    # Login form
  end

  def create
    user = User.find_by(email: params[:email])

    if user&.authenticate(params[:password])
      if user.email_verified?
        session[:user_id] = user.id
        redirect_to root_path, notice: "Logged in successfully!"
      else
        flash.now[:alert] = "Please verify your email address before logging in. Check your inbox for the verification link."
        render :new, status: :unprocessable_entity
      end
    else
      flash.now[:alert] = "Invalid email or password."
      render :new, status: :unprocessable_entity
    end
  end

  def destroy
    session[:user_id] = nil
    redirect_to root_path, notice: "Logged out successfully!"
  end
end
