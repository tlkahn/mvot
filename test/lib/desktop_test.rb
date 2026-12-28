require "test_helper"
require "open3"
require "socket"
require "timeout"

# Runs the real bin/desktop, which starts the servers for the desktop window (src-tauri).
class DesktopTest < ActiveSupport::TestCase
  setup { @port = TCPServer.open("localhost", 0) { |server| server.addr[1] } }

  # The system closes stdin even if the window is killed.
  test "runs until stdin closes and leaves no server behind" do
    Open3.popen2e(env, script) do |stdin, output, process|
      assert_equal "ready", first_line(output)
      assert_equal "200", Net::HTTP.get_response("localhost", "/up", @port).code

      stdin.close
      assert process.join(20), "bin/desktop did not stop"
    end
    assert_not listening?
  end

  test "does not use a port that belongs to another program" do
    server = TCPServer.open("localhost", @port)

    assert_match "Port #{@port} is used by another program", failure
  ensure
    server&.close
  end

  test "says why the database cannot be used" do
    missing = URI(ENV.fetch("DATABASE_URL", "postgres:///")).tap { |url| url.path = "/no_such_database" }.to_s

    assert_match(/database.*no_such_database/, failure("DATABASE_URL" => missing))
    assert_match(/database.*connection to server.*failed/, failure("DATABASE_URL" => "postgres:///any", "PGPORT" => "1"))
    assert_not listening?
  end

  test "says that Ruby is missing" do
    assert_match "needs Ruby #{RUBY_VERSION}", failure("HOME" => "/nonexistent", "PATH" => "/usr/bin:/bin")
  end

  test "production uses the only copy of the data and needs no asset build" do
    env = { "RAILS_ENV" => "production", "SECRET_KEY_BASE_DUMMY" => "1", "DATABASE_URL" => nil }
    code = "puts ActiveRecord::Base.connection_db_config.database, Rails.application.config.assets.server"
    output, = Open3.capture2e(env, "bin/rails", "runner", code, chdir: Rails.root.to_s)

    assert_equal "mvot-pre-migration-to-sqlite\ntrue\n", output
  end

  private

  def script = Rails.root.join("bin/desktop").to_s
  def env = { "RAILS_ENV" => "test", "PORT" => @port.to_s, "DESKTOP_LOG" => "log/desktop_test_#{Process.pid}.log" }

  def first_line(output) = Timeout.timeout(60) { output.gets.to_s.chomp }

  def failure(extra = {})
    output, status = Timeout.timeout(60) { Open3.capture2e(env.merge(extra), script) }
    assert_not status.success?, output
    output
  end

  def listening?
    TCPSocket.new("localhost", @port).close
    true
  rescue Errno::ECONNREFUSED
    false
  end
end
