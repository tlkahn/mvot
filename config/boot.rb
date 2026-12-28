ENV["BUNDLE_GEMFILE"] ||= File.expand_path("../Gemfile", __dir__)

require "bundler/setup" # Set up gems listed in the Gemfile.
require "bootsnap/setup" # Speed up boot time by caching expensive operations.

# Rails would listen on all interfaces in production. mvot has no protection against other machines.
ENV["BINDING"] ||= "localhost"
