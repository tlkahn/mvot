require "test_helper"
require "open3"
require "socket"
require "timeout"

# Runs the real bin/desktop, which starts the servers for the desktop window (src-tauri).
class DesktopTest < ActiveSupport::TestCase
  teardown do
    warn "bin/desktop wrote to stderr in #{name}:", File.read(errors) if !passed? && File.size?(errors)
    FileUtils.rm_f([ log, errors ])
  end

  setup { @port = TCPServer.open("127.0.0.1", 0) { |server| server.addr[1] } }

  # The system closes stdin even if the window is killed.
  test "runs until stdin closes and leaves no server behind" do
    run_desktop(env) do |stdin, output, process|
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

    run_desktop(env) do |stdin, output, _|
      assert_equal "ready", first_line(output)
      stdin.close
    end
  end

  # Otherwise mvot cannot be opened again until, for example, a PDF export has finished.
  test "stops soon even if a request is still running" do
    never_answers = TCPServer.open("127.0.0.1", 0)
    slow_service = { "TRANSLITERATION_API_URL" => "http://127.0.0.1:#{never_answers.addr[1]}" }
    run_desktop(env.merge(slow_service)) do |stdin, output, process|
      assert_equal "ready", first_line(output)
      new_text = SecureRandom.hex # The answer for a text that is already in the database needs no service.
      Thread.new { Net::HTTP.get(URI("http://localhost:#{@port}/sanskrit_fragments/analyze?paragraphs[]=#{new_text}")) rescue nil }
      Timeout.timeout(30) { never_answers.accept }

      stdin.close
      assert process.join(10), "bin/desktop did not stop"
    ensure
      never_answers.close
    end
  end

  # Otherwise mvot cannot be opened again, because the port stays in use.
  test "stops a server that does not react" do
    Dir.mktmpdir do |dir|
      File.write("#{dir}/curl", "#!/bin/sh\nexit 7\n", perm: 0o755)
      File.write("#{dir}/uv", "#!/bin/sh\ntrap '' TERM\necho $$ > #{dir}/started\nwhile :; do sleep 1; done\n", perm: 0o755)

      run_desktop(env.merge("PATH" => "#{dir}:#{ENV["PATH"]}")) do |stdin, _, process|
        Timeout.timeout(30) { sleep 0.1 until File.size?("#{dir}/started") }
        stdin.close
        assert process.join(15), "bin/desktop did not stop"

        # bin/desktop does not wait for a killed program. The system may need a moment to remove it.
        pid = File.read("#{dir}/started").to_i
        50.times { running?(pid) ? sleep(0.1) : break }
        assert_not running?(pid), "Still there: #{`ps -o pid,ppid,stat,etime,args -p #{pid}`}"
      end
    end
  end

  test "does not use a port that belongs to another program" do
    server = TCPServer.open("localhost", @port)

    assert_match "Port #{@port} is used by another program", start_error
  ensure
    server&.close
  end

  test "is not fooled by a program that takes the port while mvot is starting" do
    run_desktop(env) do |stdin, output, process|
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
      run_desktop(env.merge(path, "TRANSLITERATION_API_URL" => "http://127.0.0.1:1")) do |stdin, output, _|
        assert_equal "ready", first_line(output)
        stdin.close
      end
    end
  end

  test "says why the database cannot be used" do
    Dir.mktmpdir do |dir|
      production = { "RAILS_ENV" => "production", "DATABASE_URL" => nil, "MVOT_DATABASE" => "#{dir}/mvot.sqlite3" }

      assert_match "no data in #{dir}/mvot.sqlite3", start_error(production)
      File.write("#{dir}/mvot.sqlite3", "This is not a database. " * 100)
      assert_match(/cannot use its database.*file is not a database/, start_error(production))
    end
    assert_not listening?
  end

  test "says that Ruby is missing" do
    assert_match "needs Ruby #{RUBY_VERSION}", start_error("HOME" => "/nonexistent", "PATH" => "/usr/bin:/bin")
  end

  # The window shows what bin/desktop writes to stdout. Bash runs the file in BASH_ENV when it starts.
  test "tells the window only the reason, not the messages of bash" do
    Dir.mktmpdir do |dir|
      File.write("#{dir}/message", "echo 'child setpgid (1 to 1): Operation not permitted' >&2\n")
      no_ruby = { "HOME" => "/nonexistent", "PATH" => "/usr/bin:/bin", "BASH_ENV" => "#{dir}/message" }

      reason = "mvot needs Ruby #{RUBY_VERSION}. It was not found in ~/.rubies.\nDetails: #{Rails.root.join(log)}\n"
      assert_equal reason, start_error(no_ruby)
    end
  end

  test "production uses the data in the home folder and needs no asset build" do
    env = { "RAILS_ENV" => "production", "SECRET_KEY_BASE_DUMMY" => "1", "DATABASE_URL" => nil, "MVOT_DATABASE" => nil }
    code = "puts ActiveRecord::Base.connection_db_config.database, Rails.application.config.assets.server"
    output, = Open3.capture2e(env, "bin/rails", "runner", code, chdir: Rails.root.to_s)

    assert_equal "#{Dir.home}/Library/Application Support/mvot/mvot.sqlite3\ntrue\n", output
  end

  private

  def script = Rails.root.join("bin/desktop").to_s
  def env = { "RAILS_ENV" => "test", "PORT" => @port.to_s, "DESKTOP_LOG" => log, "TRANSLITERATION_API_URL" => nil }
  def log = "log/desktop_test_#{Process.pid}.log"
  def errors = "#{log}.stderr"

  # Reads only stdout, as the desktop window does. Bash can write harmless messages to stderr.
  # Open3 waits forever if bin/desktop does not stop. This says what it was doing instead.
  def run_desktop(env)
    stdin, output, process = Open3.popen2(env, script, err: [ errors, "a" ])
    yield stdin, output, process
  ensure
    stdin.close
    flunk "bin/desktop did not stop. #{$!&.message}\n#{kill_desktop(process.pid)}" unless process.join(20)
    output.close
  end

  def kill_desktop(pid)
    processes = `ps -A -o pid,ppid,stat,etime,args`.lines.map(&:strip)
    children = processes.filter_map { |line| line.to_i if line.split[1].to_i == pid }
    children.each { |child| Process.kill("ABRT", -child) rescue nil } # Ruby then writes its stack to the log.
    sleep 2
    (children.map { |child| -child } << pid).each { |target| Process.kill("KILL", target) rescue nil }
    [ *processes.select { |line| line.match?(/desktop|ruby|puma|rails/) }, *File.readlines(log).grep_v(/^\s*\d+ \/|\.rb$|\.so$/).first(150) ].join("\n")
  end

  def first_line(output) = Timeout.timeout(60) { output.gets.to_s.chomp }

  def start_error(extra = {})
    run_desktop(env.merge(extra)) do |_, output, process|
      text = Timeout.timeout(60) { output.read }
      assert_not process.value.success?, text
      text
    end
  end

  def running?(pid)
    Process.kill(0, pid)
    true
  rescue Errno::ESRCH
    false
  end

  def listening?
    TCPSocket.new("localhost", @port).close
    true
  rescue Errno::ECONNREFUSED
    false
  end
end
