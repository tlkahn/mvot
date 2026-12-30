# What an interrupted run of the system tests left running: headless Chrome and its chromedriver (#103)
require "fileutils"
require "open3"

module StrandedChrome
  Entry = Data.define(:pid, :ppid, :command, :arguments)

  # chromes: pid => its profile folder. drivers: pids.
  Found = Data.define(:chromes, :drivers)

  # Selenium's headless_chrome starts Chrome with these. The user's own browsers have none of them.
  FLAGS = %w[--test-type=webdriver --enable-automation --headless].freeze

  # chromedriver makes the profile of each Chrome in the temporary folder
  PROFILE = /\Aorg\.chromium\.Chromium\.scoped_dir\.[A-Za-z0-9]+\z/

  module_function

  # Before the system tests: stops what an earlier run left, and says so in one line
  def clean_up(out: $stdout, processes: method(:processes), stop: method(:stop), tmpdir: Dir.tmpdir)
    found = find(processes.(), tmpdir:)
    return if found.chromes.empty? && found.drivers.empty?

    removed = stop.(found)
    stopped = { "Chrome" => found.chromes.keys, "chromedriver" => found.drivers }.reject { |_, pids| pids.empty? }
    out.puts "Stopped #{stopped.map { |name, pids| "#{name} #{pids.join(", ")}" }.join(" and ")}, " \
      "left by an interrupted run of the system tests (#103). Removed #{removed.size} profile folder#{"s" unless removed.size == 1}."
  rescue StandardError => error
    out.puts "Could not look for Chrome left by an interrupted run of the system tests (#103): #{error.message}"
  end

  def find(processes, tmpdir: Dir.tmpdir)
    drivers = processes.select { |process| process.ppid == 1 && File.basename(process.command) == "chromedriver" }.map(&:pid)
    orphans = [ 1, *drivers ]
    chromes = processes.filter_map do |process|
      next unless orphans.include?(process.ppid) && automated?(process)

      profile = profile(process, tmpdir)
      [ process.pid, profile ] if profile
    end
    Found.new(chromes: chromes.to_h, drivers:)
  end

  # TERM, and KILL for what still runs after wait seconds. Then deletes the profile of each Chrome that has stopped, and returns those folders.
  def stop(found, kill: Process.method(:kill), alive: method(:alive?), wait: 5)
    pids = found.chromes.keys + found.drivers
    pids.each { |pid| signal(kill, "TERM", pid) }
    wait_for(pids, alive, wait)
    pids.select(&alive).each { |pid| signal(kill, "KILL", pid) }
    wait_for(pids, alive, 1)

    stopped = found.chromes.reject { |pid, _| alive.(pid) }.values
    FileUtils.rm_rf(stopped)
    stopped
  end

  def wait_for(pids, alive, seconds)
    deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + seconds
    sleep 0.1 while pids.any?(&alive) && Process.clock_gettime(Process::CLOCK_MONOTONIC) < deadline
  end

  # It may have stopped by itself since ps listed it
  def signal(kill, name, pid)
    kill.(name, pid)
  rescue Errno::ESRCH
  end

  def alive?(pid)
    Process.kill(0, pid)
    true
  rescue Errno::ESRCH
    false
  rescue Errno::EPERM
    true
  end

  # The command is the full path on macOS. Arguments are read only to look for the flags and the profile.
  def processes
    arguments = ps("pid=,args=").to_h { |line| line.split(" ", 2) }
    ps("pid=,ppid=,comm=").map do |line|
      pid, ppid, command = line.split(" ", 3)
      Entry.new(pid: Integer(pid), ppid: Integer(ppid), command:, arguments: arguments.fetch(pid, command))
    end
  end

  def ps(columns)
    output, status = Open3.capture2("ps", "-A", "-o", columns)
    raise "ps -o #{columns} failed: #{status}" unless status.success?

    output.lines.map(&:strip).reject(&:empty?)
  end

  def automated?(process)
    arguments = process.arguments.split
    FLAGS.all? { |flag| arguments.include?(flag) }
  end

  # Its --user-data-dir, if that is one of chromedriver's folders directly in tmpdir
  def profile(chrome, tmpdir)
    folder = chrome.arguments[/--user-data-dir=(\S+)/, 1] or return
    folder = File.expand_path(folder)
    folder if File.dirname(folder) == File.expand_path(tmpdir) && File.basename(folder).match?(PROFILE)
  end
end
