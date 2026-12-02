# Sends errors and performance traces to GlitchTip (Sentry-compatible).
# SENTRY_DSN comes from the compose file; without it the SDK stays disabled.
dsn = ENV["SENTRY_DSN"].to_s.strip

if dsn.empty?
  Rails.logger.warn "SENTRY_DSN is empty: events will NOT be sent. Run scripts/create-demo-project.sh"
else
  Sentry.init do |config|
    config.dsn = dsn
    config.environment = ENV.fetch("SENTRY_ENVIRONMENT", "local")
    config.release = ENV.fetch("SENTRY_RELEASE", "rails-demo@1.0.0")
    # Structured logs need no flag in sentry-ruby 7.x: use Sentry.logger.* (shown under Logs)
    config.breadcrumbs_logger = [:active_support_logger, :http_logger]
    # 1.0 = trace every request (fine for a demo, lower it in real apps)
    config.traces_sample_rate = Float(ENV.fetch("SENTRY_TRACES_SAMPLE_RATE", "1.0"))
  end
end
