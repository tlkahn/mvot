class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: { chrome: "90+", firefox: "88+", safari: "14+" }
  skip_before_action :verify_authenticity_token
end
