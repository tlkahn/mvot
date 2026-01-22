class PasswordsController < ApplicationController
  before_action :require_verified_user!

  def edit
  end

  def update
    unless current_user.authenticate(params[:current_password])
      flash.now[:alert] = "Current password is incorrect."
      render :edit, status: :unprocessable_entity
      return
    end

    if params[:password] != params[:password_confirmation]
      flash.now[:alert] = "New passwords do not match."
      render :edit, status: :unprocessable_entity
      return
    end

    if params[:password].to_s.length < 6
      flash.now[:alert] = "New password is too short (minimum is 6 characters)."
      render :edit, status: :unprocessable_entity
      return
    end

    current_user.password = params[:password]

    if current_user.save
      redirect_to works_path, notice: "Password updated successfully."
    else
      flash.now[:alert] = current_user.errors.full_messages.join(", ")
      render :edit, status: :unprocessable_entity
    end
  end
end
