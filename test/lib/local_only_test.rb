require "test_helper"
require "open3"
require "puma/configuration"

# mvot has no protection against other machines, so it must never be reachable from one.
class LocalOnlyTest < ActiveSupport::TestCase
  # `rails server -p` ignores the bind in config/puma.rb and takes its host from BINDING.
  # A value left over in the shell must not open mvot to other machines.
  test "production answers for local host names and rails server defaults to loopback" do
    env = { "RAILS_ENV" => "production", "SECRET_KEY_BASE_DUMMY" => "1", "BINDING" => "0.0.0.0" }
    out, status = Open3.capture2e(env, "bin/rails", "runner", 'puts [ ENV["BINDING"], *Rails.application.config.hosts ].join(" ")', chdir: Rails.root.to_s)

    assert status.success?, out
    assert_equal "localhost localhost 127.0.0.1", out.lines.last.strip
  end

  test "Puma listens on loopback" do
    config = Puma::Configuration.new(config_files: [ Rails.root.join("config/puma.rb").to_s ])
    config.clamp

    assert_match %r{\Atcp://localhost:\d+\z}, config.options[:binds].sole
  end
end
