class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: { chrome: "90+", firefox: "88+", safari: "14+" }

  around_action :set_version_user

  helper_method :current_user, :logged_in?, :admin?, :unreviewed_versions_count

  private

  def set_version_user
    Thread.current[:version_user] = current_user
    yield
  ensure
    Thread.current[:version_user] = nil
  end

  def unreviewed_versions_count
    @unreviewed_versions_count ||= Version.unreviewed.count
  end

  def current_user
    @current_user ||= User.find_by(id: session[:user_id]) if session[:user_id]
  end

  def logged_in?
    current_user.present?
  end

  def admin?
    current_user&.admin?
  end

  def require_login!
    return if performed?
    unless logged_in?
      flash[:alert] = "You must be logged in to access this page."
      redirect_to login_path
    end
  end

  def require_verified_user!
    return if performed?
    unless logged_in?
      flash[:alert] = "You must be logged in to access this page."
      redirect_to login_path
      return
    end
    unless current_user.email_verified?
      flash[:alert] = "Please verify your email address to access this page."
      redirect_to login_path
    end
  end

  def require_admin!
    return if performed?
    unless admin?
      flash[:alert] = "You must be an administrator to access this page."
      redirect_to root_path
    end
  end

  def log_dev_auth_link(label, url)
    return unless Rails.env.development?

    Rails.logger.info "\n#{"=" * 60}"
    Rails.logger.info "[DEV] #{label}:"
    Rails.logger.info url
    Rails.logger.info "#{"=" * 60}\n"
  end
end
