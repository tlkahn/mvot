require "ipaddr"

# mvot has no protection against other machines, so it answers none, even if the server listens on all interfaces.
class ThisComputerOnly
  def initialize(app)
    @app = app
  end

  def call(env)
    return @app.call(env) if IPAddr.new(env["REMOTE_ADDR"]).native.loopback?

    [ 403, { "content-type" => "text/plain" }, [ "mvot answers this computer only.\n" ] ]
  end
end
