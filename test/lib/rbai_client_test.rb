require "test_helper"
require "socket"

class RbaiClientTest < ActiveSupport::TestCase
  test "a streamed answer arrives in parts" do
    parts = %w[ra ma].map { |text| "data: #{{ choices: [ { delta: { content: text } } ] }.to_json}\n\n" }

    assert_equal %w[ra ma], stream("200 OK", parts.join + "data: [DONE]\n\n")
  end

  # With a wrong key, the answer looked like an empty text.
  test "a refused streaming request raises an error" do
    error = assert_raises(RuntimeError) { stream("401 Unauthorized", "{}") }
    assert_match "401", error.message
  end

  private

  def stream(status, body)
    server = TCPServer.new("127.0.0.1", 0)
    answer = Thread.new do
      client = server.accept
      client.readpartial(65_536)
      client.write("HTTP/1.1 #{status}\r\nContent-Length: #{body.bytesize}\r\nConnection: close\r\n\r\n#{body}")
      client.close
    end
    client = Rbai::Client.new(provider: :openai, api_key: "mock", stream: true, retries: 0)
    client.instance_variable_set(:@base_uri, "http://127.0.0.1:#{server.addr[1]}")

    [].tap { |chunks| client.generate_content("rāmaḥ") { |chunk| chunks << chunk } }
  ensure
    answer&.kill
    server&.close
  end
end
