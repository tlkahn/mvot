class ApplicationController < ActionController::Base
  prepend_before_action :refuse_other_websites

  # Older versions of Firefox and Safari do not send Sec-Fetch-Site, which the guard above needs.
  allow_browser versions: { chrome: 90, firefox: 90, safari: 16.4 }

  private

  # mvot has no sign-in, so any website open in a browser on this Mac could use it in the background,
  # for example to start paid AI requests. CSRF protection does not cover GET requests.
  # A page on another port of localhost counts as "same-site".
  def refuse_other_websites
    head :forbidden if request.headers["Sec-Fetch-Site"].in?(%w[cross-site same-site])
  end
end
