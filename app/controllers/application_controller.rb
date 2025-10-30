class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: { chrome: "90+", firefox: "88+", safari: "14+" }
  skip_before_action :verify_authenticity_token

  before_action :set_current_user

  private

  def set_current_user
    @current_user = User.find_by(id: session[:user_id]) if session[:user_id]
  end

  def current_user
    @current_user
  end
  helper_method :current_user

  def logged_in?
    current_user.present?
  end
  helper_method :logged_in?

  def authenticate_user!
    unless logged_in?
      redirect_to login_path, alert: "Please log in to continue."
    end
  end

  def require_admin!
    unless current_user&.admin?
      redirect_to root_path, alert: "Access denied. Admin privileges required."
    end
  end

  def admin?
    current_user&.admin?
  end
  helper_method :admin?

  def premium_user?
    current_user&.premium_user? || current_user&.admin?
  end
  helper_method :premium_user?

  def guest?
    !logged_in?
  end
  helper_method :guest?
end
