ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
require "mocha/minitest"

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    # Configure fixture class mappings for irregular plurals
    set_fixture_class lacunae: Lacuna

    # Versionable reads the acting user from a thread-local; reset it so one
    # test's user cannot leak into the next test on the same thread.
    setup { Thread.current[:version_user] = nil }

    # Add more helper methods to be used by all tests here...
  end
end
