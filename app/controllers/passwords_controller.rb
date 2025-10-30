class PasswordsController < ApplicationController
  before_action :authenticate_user!

  def edit
    # Edit password form
  end

  def update
    if current_user.authenticate(params[:current_password])
      if current_user.update(password_params)
        redirect_to root_path, notice: "Password updated successfully!"
      else
        render :edit, status: :unprocessable_entity
      end
    else
      flash.now[:alert] = "Current password is incorrect."
      render :edit, status: :unprocessable_entity
    end
  end

  private

  def password_params
    params.require(:user).permit(:password, :password_confirmation)
  end
end
