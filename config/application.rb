require_relative "boot"

require "rails/all"
require_relative "local_settings"
require_relative "this_computer_only"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module Mvot
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    config.middleware.insert_before 0, ThisComputerOnly

    # Both use the same file, the only copy of the data. db:drop and similar commands refuse to delete it.
    config.active_record.protected_environments = %w[development production]

    # mvot stores no attachments. Without this, Rails asks for the gem image_processing at every start.
    config.active_storage.variant_processor = :disabled

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks scripts])

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")

    LocalSettings.load!
  end
end
