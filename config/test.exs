import Config

config :appsignal, :config, active: false

config :medi_apps_platform, Oban, testing: :manual
config :medi_apps_platform, token_signing_secret: "MdYaJNU8OMXMF97mXh/k50SVWQgUHy5Q"
config :bcrypt_elixir, log_rounds: 1
config :ash, policies: [show_policy_breakdowns?: true], disable_async?: true

# Configure your database
#
# The MIX_TEST_PARTITION environment variable can be used
# to provide built-in test partitioning in CI environment.
# Run `mix help test` for more information.
config :medi_apps_platform, MediAppsPlatform.Repo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "medi_apps_platform_test#{System.get_env("MIX_TEST_PARTITION")}",
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: System.schedulers_online() * 2

# We don't run a server during test. If one is required,
# you can enable the server option below.
config :medi_apps_platform, MediAppsPlatformWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: "ri5VUC8ZaKeAJ5nZtenFc2cM54jf0ACbmw/2Xw/kc5Cjs2F6jrFjv/8h4EGu+uM9",
  server: false

# In test we don't send emails
config :medi_apps_platform, MediAppsPlatform.Mailer, adapter: Swoosh.Adapters.Test

# Disable swoosh api client as it is only required for production adapters
config :swoosh, :api_client, false

# Print only warnings and errors during test
config :logger, level: :warning

# Initialize plugs at runtime for faster test compilation
config :phoenix, :plug_init_mode, :runtime

# Enable helpful, but potentially expensive runtime checks
config :phoenix_live_view,
  enable_expensive_runtime_checks: true

# Disable FunWithFlags cache and notifications for predictable test behavior
config :fun_with_flags, :cache, enabled: false
config :fun_with_flags, :cache_bust_notifications, enabled: false
