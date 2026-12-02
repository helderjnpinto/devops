Rails.application.routes.draw do
  get "up" => "rails/health#show"
  root "demo#index"

  # healthy
  get "ok",       to: "demo#ok"

  # errors
  get "errors/zero_division", to: "demo#zero_division"
  get "errors/no_method",     to: "demo#no_method"
  get "errors/custom",        to: "demo#custom"
  get "errors/context",       to: "demo#context"
  get "errors/handled",       to: "demo#handled"
  get "errors/message",       to: "demo#message"
  get "errors/flaky",         to: "demo#flaky"

  # logs
  get "logs/levels", to: "demo#log_levels"
  get "logs/burst",  to: "demo#log_burst"

  # performance
  get "perf/slow",     to: "demo#slow"
  get "perf/cpu",      to: "demo#cpu"
  get "perf/spans",    to: "demo#spans"
  get "perf/external", to: "demo#external"
end
