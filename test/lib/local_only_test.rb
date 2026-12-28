require "test_helper"
require "open3"
require "puma/configuration"

# mvot has no protection against other machines, so it must never be reachable from one.
class LocalOnlyTest < ActiveSupport::TestCase
  test "production answers for local host names only" do
    env = { "RAILS_ENV" => "production", "SECRET_KEY_BASE_DUMMY" => "1" }
    out, status = Open3.capture2e(env, "bin/rails", "runner", "puts Rails.application.config.hosts.inspect", chdir: Rails.root.to_s)

    assert status.success?, out
    assert_equal %w[localhost 127.0.0.1].inspect, out.lines.last.strip
  end

  test "Puma listens on loopback" do
    config = Puma::Configuration.new(config_files: [ Rails.root.join("config/puma.rb").to_s ])
    config.clamp

    assert_match %r{\Atcp://localhost:\d+\z}, config.options[:binds].sole
  end

  # `rails server -p` ignores the bind in config/puma.rb and takes its host from here.
  test "rails server defaults to loopback in every environment" do
    assert_equal "localhost", ENV["BINDING"]
  end
end
