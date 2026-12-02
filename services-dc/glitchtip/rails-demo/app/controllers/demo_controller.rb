require "net/http"

class DemoController < ActionController::Base
  class DemoError < StandardError; end

  ENDPOINTS = [
    ["Healthy", [
      ["/ok", "fast 200, shows a normal transaction"]
    ]],
    ["Errors (appear under Issues)", [
      ["/errors/zero_division", "unhandled ZeroDivisionError -> 500"],
      ["/errors/no_method", "unhandled NoMethodError on nil -> 500"],
      ["/errors/custom", "unhandled custom DemoError -> 500"],
      ["/errors/context", "error with user, tags and extra context"],
      ["/errors/handled", "rescued, reported with Sentry.capture_exception -> 200"],
      ["/errors/message", "Sentry.capture_message (warning, no exception)"],
      ["/errors/flaky?rate=0.3", "fails randomly, good for error-rate charts"]
    ]],
    ["Logs (appear under Logs)", [
      ["/logs/levels", "one log per level: trace, debug, info, warn, error, fatal"],
      ["/logs/burst?n=30", "n logs with random levels and attributes"]
    ]],
    ["Performance (appear under Performance)", [
      ["/perf/slow?ms=1500", "sleeps for ms milliseconds"],
      ["/perf/cpu?ms=800", "busy loop, CPU bound"],
      ["/perf/spans", "12 similar fake DB queries (N+1 pattern) plus a cache call"],
      ["/perf/external", "outbound HTTP call (to this app's /ok), shows an http.client span"]
    ]]
  ].freeze

  def index
    rows = ENDPOINTS.map do |title, items|
      lis = items.map { |path, desc| "<li><a href=\"#{path}\"><code>#{path}</code></a> &mdash; #{ERB::Util.h(desc)}</li>" }.join
      "<h2>#{ERB::Util.h(title)}</h2><ul>#{lis}</ul>"
    end.join
    status = Sentry.initialized? ? "Sentry enabled" : "Sentry DISABLED (no SENTRY_DSN)"
    render html: "<h1>GlitchTip Rails demo</h1><p>#{status}</p>#{rows}".html_safe
  end

  def ok
    render plain: "ok"
  end

  # --- errors -------------------------------------------------------------

  def zero_division
    divisor = Integer(params.fetch(:n, 0))
    render plain: (10 / divisor).to_s
  end

  def no_method
    user = nil
    render plain: user.name.upcase
  end

  def custom
    raise DemoError, "Custom demo error from /errors/custom"
  end

  def context
    Sentry.set_user(id: "demo-user-42", username: "demo")
    Sentry.set_tags(feature: "checkout", plan: "pro")
    Sentry.set_context("order", { id: 1234, items: 3, total_cents: 4599 })
    raise DemoError, "Payment failed for order 1234"
  end

  def handled
    raise DemoError, "Handled error: reported but the request still succeeds"
  rescue DemoError => e
    Sentry.capture_exception(e)
    render plain: "handled and reported"
  end

  def message
    Sentry.capture_message("Something worth a look (warning)", level: :warning)
    render plain: "message sent"
  end

  def flaky
    rate = params.fetch(:rate, 0.3).to_f
    raise DemoError, "Random failure (rate=#{rate})" if rand < rate
    render plain: "survived"
  end

  # --- logs ---------------------------------------------------------------

  def log_levels
    Sentry.logger.trace("Trace log: very detailed step")
    Sentry.logger.debug("Debug log for request %{request_id}", request_id: request.request_id)
    Sentry.logger.info("User %{user} opened the dashboard", user: "demo-user-42")
    Sentry.logger.warn("Cache miss rate is high: %{rate}", rate: 0.42)
    Sentry.logger.error("Payment provider returned %{status}", status: 502)
    Sentry.logger.fatal("Database connection lost, shutting down worker")
    render plain: "emitted 6 logs, one per level"
  end

  def log_burst
    n = params.fetch(:n, 30).to_i.clamp(1, 500)
    levels = %i[trace debug info warn error fatal]
    n.times do |i|
      level = levels.sample
      Sentry.logger.public_send(level, "Burst log %{i} of %{n}", i: i + 1, n: n, source: "log_burst")
    end
    render plain: "emitted #{n} logs"
  end

  # --- performance --------------------------------------------------------

  def slow
    ms = params.fetch(:ms, 1500).to_i.clamp(0, 10_000)
    sleep(ms / 1000.0)
    render plain: "slept #{ms}ms"
  end

  def cpu
    ms = params.fetch(:ms, 800).to_i.clamp(0, 10_000)
    deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + ms / 1000.0
    x = 0
    x += Math.sqrt(x + 1) while Process.clock_gettime(Process::CLOCK_MONOTONIC) < deadline
    render plain: "burned CPU for #{ms}ms"
  end

  def spans
    12.times do |i|
      Sentry.with_child_span(op: "db.query", description: "SELECT * FROM orders WHERE user_id = #{i + 1}") do
        sleep 0.03
      end
    end
    Sentry.with_child_span(op: "cache.get", description: "GET dashboard:summary") { sleep 0.01 }
    render plain: "ran 12 queries + 1 cache call"
  end

  def external
    url = URI(ENV.fetch("EXTERNAL_URL", "http://localhost:3000/ok"))
    res = Net::HTTP.get_response(url)
    render plain: "GET #{url} -> #{res.code}"
  end
end
