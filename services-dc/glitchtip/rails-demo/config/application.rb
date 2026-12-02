require "bundler/setup"
require "rails"
require "action_controller/railtie"
Bundler.require(:default)

module RailsDemo
  # Deliberately tiny: no database, no assets. Just routes that fail or are slow.
  class Application < Rails::Application
    config.load_defaults 8.1
    config.eager_load = true
    config.hosts.clear
    config.secret_key_base = ENV.fetch("SECRET_KEY_BASE", "demo-only-not-a-real-secret")
    config.logger = ActiveSupport::Logger.new($stdout)
    config.log_level = :info
    config.consider_all_requests_local = false
  end
end
