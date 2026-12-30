require "test_helper"
require "support/stranded_chrome"

class StrandedChromeTest < ActiveSupport::TestCase
  TMPDIR = "/var/folders/9j/abc/T"
  PROFILE = "#{TMPDIR}/org.chromium.Chromium.scoped_dir.BBPrFb".freeze
  CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome".freeze
  CHROMEDRIVER = "/Users/someone/.cache/selenium/chromedriver/mac-arm64/159.0.8154.112/chromedriver".freeze
  RUBY = "/Users/someone/.rubies/ruby-3.3.14/bin/ruby".freeze

  test "stops a test Chrome whose chromedriver is gone" do
    found = find(test_chrome(60038, ppid: 1))

    assert_equal({ 60038 => PROFILE }, found.chromes)
    assert_empty found.drivers
  end

  test "leaves a test Chrome whose chromedriver works for a running test" do
    found = find(entry(59897, 59080, RUBY), chromedriver(60036, ppid: 59897), test_chrome(60038, ppid: 60036))

    assert_empty found.chromes
    assert_empty found.drivers
  end

  # Selenium starts chromedriver in its own process group, so killing the test's group misses it
  test "stops a chromedriver whose test is gone, and its Chrome" do
    found = find(chromedriver(60036, ppid: 1), test_chrome(60038, ppid: 60036))

    assert_equal({ 60038 => PROFILE }, found.chromes)
    assert_equal [ 60036 ], found.drivers
  end

  test "leaves the user's own browsers and the crash handlers" do
    brave = "/Applications/Brave Browser.app/Contents/MacOS/Brave Browser"
    crashpad = "/Applications/Google Chrome.app/Contents/Frameworks/Google Chrome Framework.framework/Versions/159.0.8154.113/Helpers/chrome_crashpad_handler"
    found = find(
      entry(501, 1, CHROME, "#{CHROME} --restore-last-session"),
      entry(502, 1, brave),
      entry(503, 1, crashpad, "#{crashpad} --monitor-self-annotation=ptype=crashpad-handler --database=/Users/someone/Library/Application Support/Google/Chrome/Crashpad --handshake-fd=5"),
      entry(60041, 1, crashpad, "#{crashpad} --database=/Users/someone/Library/Application Support/Google/Chrome/Crashpad --handshake-fd=7")
    )

    assert_empty found.chromes
    assert_empty found.drivers
  end

  # They stop with their Chrome
  test "leaves the helpers of a stranded Chrome" do
    helper = "/Applications/Google Chrome.app/Contents/Frameworks/Google Chrome Framework.framework/Versions/159.0.8154.113/Helpers/Google Chrome Helper (Renderer).app/Contents/MacOS/Google Chrome Helper (Renderer)"
    found = find(test_chrome(60038, ppid: 1), entry(60053, 60038, helper, "#{helper} --type=renderer --enable-automation --headless --test-type=webdriver --user-data-dir=#{PROFILE}"))

    assert_equal [ 60038 ], found.chromes.keys
  end

  # Its profile is what gets deleted
  test "leaves an automated Chrome whose profile is not one of chromedriver's in the temporary folder" do
    found = find(
      test_chrome(701, ppid: 1, profile: "#{TMPDIR}/playwright_chromiumdev_profile-Xy12"),
      test_chrome(702, ppid: 1, profile: "/Users/someone/org.chromium.Chromium.scoped_dir.BBPrFb"),
      test_chrome(703, ppid: 1, profile: "#{TMPDIR}/work/org.chromium.Chromium.scoped_dir.BBPrFb"),
      test_chrome(704, ppid: 1, profile: "#{TMPDIR}/org.chromium.Chromium.scoped_dir.../../Documents"),
      entry(705, 1, CHROME, "#{CHROME} --enable-automation --headless --test-type=webdriver")
    )

    assert_empty found.chromes
  end

  test "stops with TERM, and with KILL what still runs after the wait" do
    signals = []
    running = [ 60036, 60038 ]
    kill = ->(signal, pid) { signals << [ signal, pid ]; running.delete(60038) if signal == "TERM" && pid == 60038; running.delete(pid) if signal == "KILL" }

    StrandedChrome.stop(stranded, kill:, alive: running.method(:include?), wait: 0.2)

    assert_equal [ [ "TERM", 60038 ], [ "TERM", 60036 ], [ "KILL", 60036 ] ], signals
  end

  test "deletes the profile of a Chrome that has stopped" do
    Dir.mktmpdir do |tmpdir|
      profile = make_profile(tmpdir)

      assert_equal [ profile ], StrandedChrome.stop(stranded(profile:), kill: ->(*) { }, alive: ->(_) { false }, wait: 0)
      assert_not File.exist?(profile)
    end
  end

  test "keeps the profile of a Chrome that still runs" do
    Dir.mktmpdir do |tmpdir|
      profile = make_profile(tmpdir)

      assert_empty StrandedChrome.stop(stranded(profile:), kill: ->(*) { }, alive: ->(pid) { pid == 60038 }, wait: 0)
      assert File.exist?(File.join(profile, "Default", "Preferences"))
    end
  end

  test "reads the processes that run now" do
    pid = Process.spawn("sleep", "30")
    child = StrandedChrome.processes.find { |process| process.pid == pid }

    assert_equal Process.pid, child&.ppid
    assert_equal "sleep", File.basename(child.command)
    assert_equal "sleep 30", child.arguments
  ensure
    Process.kill("KILL", pid)
    Process.wait(pid)
  end

  test "tells a running process from one that has stopped" do
    pid = Process.spawn("true")
    Process.wait(pid)

    assert StrandedChrome.alive?(Process.pid)
    assert_not StrandedChrome.alive?(pid)
  end

  test "says in one line what it stopped" do
    out = StringIO.new
    processes = -> { [ chromedriver(60036, ppid: 1), test_chrome(60038, ppid: 60036) ] }
    stop = ->(found) { assert_equal stranded, found; [ PROFILE ] }

    StrandedChrome.clean_up(out:, processes:, stop:, tmpdir: TMPDIR)

    assert_equal "Stopped Chrome 60038 and chromedriver 60036, left by an interrupted run of the system tests (#103). Removed 1 profile folder.\n", out.string
  end

  test "says nothing when there is nothing to stop" do
    out = StringIO.new
    stop = ->(_) { flunk "stopped something" }

    StrandedChrome.clean_up(out:, processes: -> { [ test_chrome(60038, ppid: 60036) ] }, stop:, tmpdir: TMPDIR)

    assert_empty out.string
  end

  test "lets the tests go on when it cannot look" do
    out = StringIO.new

    StrandedChrome.clean_up(out:, processes: -> { raise Errno::ENOENT, "ps" })

    assert_equal "Could not look for Chrome left by an interrupted run of the system tests (#103): No such file or directory - ps\n", out.string
  end

  private

  def make_profile(tmpdir)
    File.join(tmpdir, "org.chromium.Chromium.scoped_dir.Ab12").tap do |profile|
      FileUtils.mkdir_p(File.join(profile, "Default"))
      File.write(File.join(profile, "Default", "Preferences"), "{}")
    end
  end

  def stranded(profile: PROFILE) = StrandedChrome::Found.new(chromes: { 60038 => profile }, drivers: [ 60036 ])

  def find(*processes) = StrandedChrome.find(processes, tmpdir: "#{TMPDIR}/")

  def entry(pid, ppid, command, arguments = command) = StrandedChrome::Entry.new(pid:, ppid:, command:, arguments:)

  def chromedriver(pid, ppid:) = entry(pid, ppid, CHROMEDRIVER, "#{CHROMEDRIVER} --port=50779")

  # As chromedriver starts Chrome for Selenium's headless_chrome
  def test_chrome(pid, ppid:, profile: PROFILE, flags: "--enable-automation --headless --test-type=webdriver")
    entry(pid, ppid, CHROME, "#{CHROME} --allow-pre-commit-input --disable-background-networking #{flags} --remote-debugging-port=0 --user-data-dir=#{profile} --window-size=1400,1400 data:,")
  end
end
