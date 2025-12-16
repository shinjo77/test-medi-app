defmodule MediAppsPlatformWeb.Router do
  use MediAppsPlatformWeb, :router

  import Oban.Web.Router
  use AshAuthentication.Phoenix.Router

  import AshAuthentication.Plug.Helpers

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {MediAppsPlatformWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
    plug :load_from_session
  end

  pipeline :api do
    plug :accepts, ["json"]
    plug :load_from_bearer
    plug :set_actor, :user
  end

  pipeline :feature_flags_auth do
    plug(:feature_flags_basic_auth)
  end

  pipeline :ws_with_session do
    plug :accepts, ["json"]
    plug :fetch_session
    plug :load_from_session
  end

  scope "/", MediAppsPlatformWeb do
    pipe_through :browser

    ash_authentication_live_session :authenticated_routes do
      # in each liveview, add one of the following at the top of the module:
      #
      # If an authenticated user must be present:
      # on_mount {MediAppsPlatformWeb.LiveUserAuth, :live_user_required}
      #
      # If an authenticated user *may* be present:
      # on_mount {MediAppsPlatformWeb.LiveUserAuth, :live_user_optional}
      #
      # If an authenticated user must *not* be present:
      # on_mount {MediAppsPlatformWeb.LiveUserAuth, :live_no_user}

      live "/session", SessionLive, :new
      live "/session/:session_id", SessionLive, :show
    end
  end

  scope "/", MediAppsPlatformWeb do
    pipe_through :browser

    get "/", PageController, :home
    auth_routes AuthController, MediAppsPlatform.Accounts.User, path: "/auth"
    sign_out_route AuthController

    # Remove these if you'd like to use your own authentication views
    sign_in_route register_path: "/register",
                  reset_path: "/reset",
                  auth_routes_prefix: "/auth",
                  on_mount: [{MediAppsPlatformWeb.LiveUserAuth, :live_no_user}],
                  overrides: [
                    MediAppsPlatformWeb.AuthOverrides,
                    Elixir.AshAuthentication.Phoenix.Overrides.DaisyUI
                  ]

    # Remove this if you do not want to use the reset password feature
    reset_route auth_routes_prefix: "/auth",
                overrides: [
                  MediAppsPlatformWeb.AuthOverrides,
                  Elixir.AshAuthentication.Phoenix.Overrides.DaisyUI
                ]

    # Remove this if you do not use the confirmation strategy
    confirm_route MediAppsPlatform.Accounts.User, :confirm_new_user,
      auth_routes_prefix: "/auth",
      overrides: [
        MediAppsPlatformWeb.AuthOverrides,
        Elixir.AshAuthentication.Phoenix.Overrides.DaisyUI
      ]

    # Remove this if you do not use the magic link strategy.
    magic_sign_in_route(MediAppsPlatform.Accounts.User, :magic_link,
      auth_routes_prefix: "/auth",
      overrides: [
        MediAppsPlatformWeb.AuthOverrides,
        Elixir.AshAuthentication.Phoenix.Overrides.DaisyUI
      ]
    )
  end

  # Audio WebSocket endpoint
  scope "/ws", MediAppsPlatformWeb do
    pipe_through :ws_with_session

    get "/recording/:session_id", AudioSocketController, :upgrade
  end

  # Enable LiveDashboard and Swoosh mailbox preview in development
  if Application.compile_env(:medi_apps_platform, :dev_routes) do
    # If you want to use the LiveDashboard in production, you should put
    # it behind authentication and allow only admins to access it.
    # If your application does not have an admins-only section yet,
    # you can use Plug.BasicAuth to set up some basic authentication
    # as long as you are also using SSL (which you should anyway).
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: MediAppsPlatformWeb.Telemetry
      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end

    scope "/" do
      pipe_through :browser

      oban_dashboard("/oban")
    end
  end

  # Feature Flags Admin UI
  scope "/admin" do
    pipe_through [:browser, :feature_flags_auth]

    forward "/feature-flags", FunWithFlags.UI.Router, namespace: "admin/feature-flags"
  end

  defp feature_flags_basic_auth(conn, _opts) do
    Plug.BasicAuth.basic_auth(conn, Application.get_env(:medi_apps_platform, :basic_auth))
  end
end
