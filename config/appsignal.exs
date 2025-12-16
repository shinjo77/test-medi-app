import Config

config :appsignal, :config,
  otp_app: :medi_apps_platform,
  name: System.get_env("APPSIGNAL_APP_NAME", "MediApps"),
  push_api_key: System.get_env("APPSIGNAL_PUSH_API_KEY", ""),
  env: Mix.env()
