class ApplicationController < ActionController::Base
  before_action :refuse_other_websites

  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: { chrome: "90+", firefox: "88+", safari: "14+" }

  private

  # mvot has no sign-in, so any website open in a browser on this Mac could use it in the background,
  # for example to start paid AI requests. CSRF protection does not cover GET requests.
  # A page on another port of localhost counts as "same-site".
  def refuse_other_websites
    head :forbidden if request.headers["Sec-Fetch-Site"].in?(%w[cross-site same-site])
  end
end
