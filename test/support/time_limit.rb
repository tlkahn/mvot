# Stops a test run that takes too long, so that a test that hangs counts as a failure
module TimeLimit
  SECONDS = Integer(ENV.fetch("TEST_TIME_LIMIT", 600))

  module_function

  def start(seconds = SECONDS)
    Thread.new do
      sleep seconds
      stop("FAILED: the test run was stopped, because it took longer than #{seconds} seconds (TEST_TIME_LIMIT).", running_workers)
    end
  end

  # Like Ctrl-C, so that each process closes its browser
  def stop(message, workers)
    at_exit do
      warn "", message, *workers.values # Last, below the stack traces of the workers
      exit!(1) if workers.any? # Without the stack trace of this process. The browsers belong to the workers.
    end
    workers.each_key { |pid| signal("INT", pid) }
    100.times { workers.keys.any? { |pid| signal(0, pid) } ? sleep(0.1) : break }
    workers.each_key { |pid| signal("KILL", pid) }
    signal("INT", Process.pid)
    sleep 10
    exit!(1)
  end

  # pid => what it runs. Rails puts the name of the test into the title of its worker process.
  def running_workers
    `ps -Ao pid=,ppid=,command=`.lines.map { |line| line.strip.split(/\s+/, 3) }
      .select { |_, parent, command| parent.to_i == Process.pid && command.to_s.start_with?("Rails test worker") }
      .to_h { |pid, _, command| [ pid.to_i, command ] }
  end

  def signal(name, pid)
    Process.kill(name, pid)
  rescue Errno::ESRCH # It has ended
  end
end
