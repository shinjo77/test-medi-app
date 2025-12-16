defmodule MediAppsPlatformWeb.AudioSocketController do
  @moduledoc """
  Controller for handling WebSocket upgrade requests for audio streaming.
  Authenticates users and authorizes access to recording sessions before upgrading.
  """

  use MediAppsPlatformWeb, :controller

  import AshAuthentication.Plug.Helpers

  require Logger

  alias MediAppsPlatform.Sessions

  def upgrade(conn, %{"session_id" => session_id}) do
    Logger.info("WebSocket upgrade request - session_id: #{session_id}")

    conn = retrieve_from_session(conn, :user)
    user = conn.assigns[:current_user]

    with {:ok, user} <- authenticate_user(user),
         {:ok, session} <- authorize_session(session_id, user) do
      Logger.info("WebSocket upgrade authorized - user_id: #{user.id}, session_id: #{session_id}")

      conn
      |> WebSockAdapter.upgrade(
        MediAppsPlatformWeb.AudioSocket,
        %{user_id: user.id, session: session},
        timeout: :infinity,
        max_frame_size: 1_000_000
      )
      |> halt()
    else
      {:error, :unauthenticated} ->
        Logger.warning("WebSocket upgrade failed: unauthenticated - session_id: #{session_id}")
        conn |> put_status(:unauthorized) |> json(%{error: "Unauthorized"})

      {:error, :not_found} ->
        Logger.warning("WebSocket upgrade failed: session not found - session_id: #{session_id}")
        conn |> put_status(:not_found) |> json(%{error: "Session not found"})

      {:error, :forbidden} ->
        Logger.warning("WebSocket upgrade failed: forbidden - session_id: #{session_id}")
        conn |> put_status(:forbidden) |> json(%{error: "Forbidden"})
    end
  end

  defp authenticate_user(nil) do
    Logger.debug("Authentication failed: no user in session")
    {:error, :unauthenticated}
  end

  defp authenticate_user(user) do
    Logger.debug("User authenticated: #{user.id}")
    {:ok, user}
  end

  defp authorize_session(session_id, user) do
    Logger.debug("Authorizing session - session_id: #{session_id}, user_id: #{user.id}")

    case Sessions.get_session_by_id(session_id, actor: user) do
      {:ok, session} ->
        Logger.debug("Session authorized - session_id: #{session_id}")
        {:ok, session}

      {:error, %Ash.Error.Query.NotFound{}} ->
        Logger.debug("Session not found - session_id: #{session_id}")
        {:error, :not_found}

      {:error, %Ash.Error.Forbidden{}} ->
        Logger.debug("Session access forbidden - session_id: #{session_id}, user_id: #{user.id}")
        {:error, :forbidden}

      {:error, error} ->
        Logger.debug(
          "Session authorization error - session_id: #{session_id}, error: #{inspect(error)}"
        )

        {:error, :not_found}
    end
  end
end
