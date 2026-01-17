module Admin
  class UsersController < ApplicationController
    before_action :require_admin!
    before_action :set_user, only: [ :edit, :update, :reset_password ]

    def index
      @users = User.order(:email)
    end

    def edit
    end

    def update
      if @user.update(user_params)
        redirect_to admin_users_path, notice: "User updated successfully."
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def reset_password
      @user.generate_password_reset_token!
      log_dev_auth_link("Password Reset Link for #{@user.email}", edit_password_reset_url(token: @user.reset_password_token))
      UserMailer.password_reset(@user).deliver_later
      redirect_to admin_users_path, notice: "Password reset email sent to #{@user.email}."
    end

    private

    def set_user
      @user = User.find(params[:id])
    end

    def user_params
      params.require(:user).permit(:email, :role, :email_verified)
    end
  end
end
