defmodule MediAppsPlatform.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      MediAppsPlatformWeb.Telemetry,
      MediAppsPlatform.Repo,
      {DNSCluster,
       query: Application.get_env(:medi_apps_platform, :dns_cluster_query) || :ignore},
      {Oban,
       AshOban.config(
         Application.fetch_env!(:medi_apps_platform, :ash_domains),
         Application.fetch_env!(:medi_apps_platform, Oban)
       )},
      {Phoenix.PubSub, name: MediAppsPlatform.PubSub},
      {Registry, keys: :unique, name: MediAppsPlatform.SessionRegistry},
      # Start a worker by calling: MediAppsPlatform.Worker.start_link(arg)
      # {MediAppsPlatform.Worker, arg},
      # Start to serve requests, typically the last entry
      MediAppsPlatformWeb.Endpoint,
      {AshAuthentication.Supervisor, [otp_app: :medi_apps_platform]}
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: MediAppsPlatform.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    MediAppsPlatformWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
