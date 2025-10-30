module Admin
  class UsersController < ApplicationController
    before_action :require_admin!
    before_action :set_user, only: %i[ edit update reset_password ]

    def index
      @users = User.order(created_at: :desc)
    end

    def edit
    end

    def update
      if @user.update(user_params)
        redirect_to admin_users_path, notice: "User was successfully updated."
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def reset_password
      # Prevent sending multiple resets within a short time
      if @user.reset_password_sent_at && @user.reset_password_sent_at > 5.minutes.ago
        redirect_to edit_admin_user_path(@user), alert: "A password reset was already sent recently. Please wait a few minutes before trying again."
        return
      end

      @user.generate_password_reset_token!
      UserMailer.password_reset(@user).deliver_later

      redirect_to edit_admin_user_path(@user), notice: "Password reset email sent to #{@user.email}"
    end

    private

    def set_user
      @user = User.find(params[:id])
    end

    def user_params
      params.require(:user).permit(:email, :role)
    end
  end
end
