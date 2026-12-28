require "ipaddr"

# mvot has no protection against other machines, so it answers none, even if the server listens on all interfaces.
class ThisComputerOnly
  def initialize(app)
    @app = app
  end

  def call(env)
    return @app.call(env) if this_computer?(env["REMOTE_ADDR"])

    [ 403, { "content-type" => "text/plain" }, [ "mvot answers this computer only.\n" ] ]
  end

  private

  def this_computer?(address)
    ip = IPAddr.new(address)
    ip = ip.native if ip.ipv4_mapped?
    ip.loopback?
  end
end
