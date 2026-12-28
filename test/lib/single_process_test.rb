require "test_helper"
require "open3"

# The desktop app starts one web process. Jobs and live updates have to work inside it.
class SingleProcessTest < ActiveSupport::TestCase
  %w[development production].each do |environment|
    test "#{environment} needs no second process or database" do
      script = <<~RUBY
        puts JSON.generate(
          jobs: ActiveJob::Base.queue_adapter_name,
          cable: ActionCable.server.config.cable["adapter"],
          databases: ActiveRecord::Base.configurations.configs_for(env_name: Rails.env).map(&:name)
        )
      RUBY
      env = { "RAILS_ENV" => environment, "SECRET_KEY_BASE_DUMMY" => "1" }
      out, status = Open3.capture2e(env, "bin/rails", "runner", script, chdir: Rails.root.to_s)

      assert status.success?, out
      assert_equal({ "jobs" => "async", "cable" => "async", "databases" => [ "primary" ] }, JSON.parse(out.lines.last))
    end
  end

  # Live updates do not cross processes, and the pool has to serve web and job threads.
  test "Puma stays in one process and the database pool fits all threads" do
    [ {}, { "WEB_CONCURRENCY" => "2", "RAILS_MAX_THREADS" => "8" } ].each do |env|
      script = <<~RUBY
        require "puma/configuration"
        puma = Puma::Configuration.new(config_files: [ "config/puma.rb" ])
        puma.clamp
        jobs = ActiveJob::QueueAdapters::AsyncAdapter::Scheduler::DEFAULT_EXECUTOR_OPTIONS[:max_threads]
        puts [ puma.options[:workers], puma.options[:max_threads].to_i + jobs, ActiveRecord::Base.connection_db_config.pool ].join(" ")
      RUBY
      out, status = Open3.capture2e({ "WEB_CONCURRENCY" => nil, "RAILS_MAX_THREADS" => nil }.merge(env), "bin/rails", "runner", script, chdir: Rails.root.to_s)

      assert status.success?, out
      workers, threads, pool = out.lines.last.split.map(&:to_i)
      assert_equal 0, workers
      assert_operator pool, :>=, threads, env.inspect
    end
  end
end
