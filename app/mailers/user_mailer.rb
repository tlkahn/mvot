class UserMailer < ApplicationMailer
  def password_reset(user)
    @user = user
    @reset_url = edit_user_password_reset_url(@user.reset_password_token)

    mail to: @user.email, subject: "Password Reset Request"
  end
end
