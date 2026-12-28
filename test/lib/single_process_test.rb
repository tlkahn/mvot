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

  test "the database pool has room for web and job threads" do
    web_threads = 3
    job_threads = ActiveJob::QueueAdapters::AsyncAdapter::Scheduler::DEFAULT_EXECUTOR_OPTIONS[:max_threads]

    assert_operator ActiveRecord::Base.connection_db_config.pool, :>=, web_threads + job_threads
  end
end
