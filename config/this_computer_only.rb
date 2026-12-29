require "ipaddr"

# mvot has no sign-in. So it answers neither other machines, even if the server listens on all interfaces,
# nor other websites: a page open in a browser on this Mac could use mvot in the background, for example to
# start paid AI requests. CSRF protection does not cover GET requests.
class ThisComputerOnly
  def initialize(app)
    @app = app
  end

  def call(env)
    return refuse("mvot answers this computer only.") unless this_computer?(env["REMOTE_ADDR"])

    case env["HTTP_SEC_FETCH_SITE"]
    when "cross-site", "same-site" # A page on another port of localhost counts as "same-site".
      return refuse("mvot does not answer other websites. Type or paste the address to open it.")
    when nil
      return refuse("This browser is too old for mvot, or the address is not http://localhost.") if silent_browser?(env)
    end

    @app.call(env)
  end

  private

  def this_computer?(address)
    ip = IPAddr.new(address)
    ip = ip.native if ip.ipv4_mapped?
    ip.loopback?
  end

  # Browsers say where a request comes from, except old ones, and Chrome for WebSockets.
  # Action Cable checks the origin of those. Emacs, curl and scripts do not call themselves "Mozilla".
  def silent_browser?(env)
    env["HTTP_USER_AGENT"].to_s.start_with?("Mozilla/") && env["HTTP_UPGRADE"].to_s.downcase != "websocket"
  end

  def refuse(reason)
    [ 403, { "content-type" => "text/plain" }, [ "#{reason}\n" ] ]
  end
end
