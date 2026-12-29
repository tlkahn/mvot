require "test_helper"
require "open3"
require "socket"
require "timeout"

# Runs the real bin/desktop, which starts the servers for the desktop window (src-tauri).
class DesktopTest < ActiveSupport::TestCase
  teardown { FileUtils.rm_f(log) }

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

  # After a power cut, the number in the file can belong to any program.
  test "starts even if an old pid file names a running program" do
    FileUtils.mkdir_p("tmp/pids")
    File.write("tmp/pids/desktop-#{@port}.pid", Process.pid)

    Open3.popen2e(env, script) do |stdin, output, _|
      assert_equal "ready", first_line(output)
      stdin.close
    end
  end

  # Otherwise mvot cannot be opened again until, for example, a PDF export has finished.
  test "stops soon even if a request is still running" do
    never_answers = TCPServer.open("127.0.0.1", 0)
    slow_service = { "TRANSLITERATION_API_URL" => "http://127.0.0.1:#{never_answers.addr[1]}" }
    Open3.popen2e(env.merge(slow_service), script) do |stdin, output, process|
      assert_equal "ready", first_line(output)
      Thread.new { Net::HTTP.get(URI("http://localhost:#{@port}/sanskrit_fragments/analyze?paragraphs[]=x")) rescue nil }
      never_answers.accept

      stdin.close
      assert process.join(10), "bin/desktop did not stop"
    ensure
      never_answers.close
    end
  end

  test "does not use a port that belongs to another program" do
    server = TCPServer.open("localhost", @port)

    assert_match "Port #{@port} is used by another program", start_error
  ensure
    server&.close
  end

  test "is not fooled by a program that takes the port while mvot is starting" do
    Open3.popen2e(env, script) do |stdin, output, process|
      Timeout.timeout(30) { sleep 0.05 until File.exist?(log) && File.read(log).include?("dependencies are satisfied") }
      sleep 0.5
      server = TCPServer.open("127.0.0.1", @port)
      answers = Thread.new { loop { server.accept.tap { |client| client.write("HTTP/1.1 200 OK\r\nContent-Length: 0\r\n\r\n") }.close } }

      assert_match "Port #{@port} is used by another program", first_line(output)
    ensure
      answers&.kill
      server&.close
    end
  end

  test "says that the transliteration service cannot start" do
    Dir.mktmpdir do |dir|
      File.write("#{dir}/curl", "#!/bin/sh\ncase \"$*\" in *5001*) exit 7;; esac\nexec /usr/bin/curl \"$@\"\n", perm: 0o755)
      File.write("#{dir}/uv", "#!/bin/sh\nexit 1\n", perm: 0o755)
      path = { "PATH" => "#{dir}:#{ENV["PATH"]}" }

      assert_match "transliteration service could not start", start_error(path)

      # With another address, mvot opens, so that a wrong one can be corrected on the settings page.
      Open3.popen2e(env.merge(path, "TRANSLITERATION_API_URL" => "http://127.0.0.1:1"), script) do |stdin, output, _|
        assert_equal "ready", first_line(output)
        stdin.close
      end
    end
  end

  test "says why the database cannot be used" do
    missing = URI(ENV.fetch("DATABASE_URL", "postgres:///")).tap { |url| url.path = "/no_such_database" }.to_s

    assert_match(/database.*no_such_database/, start_error("DATABASE_URL" => missing))
    assert_match(/database.*connection to server.*failed/, start_error("DATABASE_URL" => "postgres:///any", "PGPORT" => "1"))
    assert_not listening?
  end

  test "says that Ruby is missing" do
    assert_match "needs Ruby #{RUBY_VERSION}", start_error("HOME" => "/nonexistent", "PATH" => "/usr/bin:/bin")
  end

  test "production uses the only copy of the data and needs no asset build" do
    env = { "RAILS_ENV" => "production", "SECRET_KEY_BASE_DUMMY" => "1", "DATABASE_URL" => nil }
    code = "puts ActiveRecord::Base.connection_db_config.database, Rails.application.config.assets.server"
    output, = Open3.capture2e(env, "bin/rails", "runner", code, chdir: Rails.root.to_s)

    assert_equal "mvot-pre-migration-to-sqlite\ntrue\n", output
  end

  private

  def script = Rails.root.join("bin/desktop").to_s
  def env = { "RAILS_ENV" => "test", "PORT" => @port.to_s, "DESKTOP_LOG" => log, "TRANSLITERATION_API_URL" => nil }
  def log = "log/desktop_test_#{Process.pid}.log"

  def first_line(output) = Timeout.timeout(60) { output.gets.to_s.chomp }

  def start_error(extra = {})
    Open3.popen2e(env.merge(extra), script) do |_, output, process|
      text = Timeout.timeout(60) { output.read }
      assert_not process.value.success?, text
      text
    end
  end

  def listening?
    TCPSocket.new("localhost", @port).close
    true
  rescue Errno::ECONNREFUSED
    false
  end
end
