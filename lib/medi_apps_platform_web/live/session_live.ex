defmodule MediAppsPlatformWeb.SessionLive do
  @moduledoc """
  LiveView for creating and managing audio recording sessions.
  """

  use MediAppsPlatformWeb, :live_view

  alias MediAppsPlatform.Sessions.Session

  on_mount {MediAppsPlatformWeb.LiveUserAuth, :live_user_required}

  @impl true
  def mount(_params, _session, socket) do
    {:ok, socket}
  end

  @impl true
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :new, _params) do
    socket
    |> assign(:page_title, "New Recording Session")
    |> assign(:session, nil)
    |> assign(:recording, false)
    |> assign(:socket_connected, false)
    |> assign(:total_bytes, 0)
  end

  defp apply_action(socket, :show, %{"session_id" => session_id}) do
    case Ash.get(Session, session_id, actor: socket.assigns.current_user) do
      {:ok, session} ->
        socket
        |> assign(:page_title, "Recording Session")
        |> assign(:session, session)
        |> assign(:recording, false)
        |> assign(:socket_connected, false)
        |> assign(:total_bytes, 0)

      {:error, _} ->
        socket
        |> put_flash(:error, "Session not found")
        |> push_navigate(to: ~p"/session")
    end
  end

  @impl true
  def handle_event("create_session", _params, socket) do
    case Ash.create(Session, actor: socket.assigns.current_user) do
      {:ok, session} ->
        {:noreply, push_navigate(socket, to: ~p"/session/#{session.id}")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Failed to create session")}
    end
  end

  @impl true
  def handle_event("start_recording", _params, socket) do
    socket =
      socket
      |> push_event("start_recording", %{})

    {:noreply, socket}
  end

  @impl true
  def handle_event("stop_recording", _params, socket) do
    socket =
      socket
      |> push_event("stop_recording", %{})

    {:noreply, socket}
  end

  @impl true
  def handle_event("audio_socket_connected", %{"session_id" => _session_id}, socket) do
    socket =
      socket
      |> assign(:socket_connected, true)
      |> put_flash(:info, "Audio WebSocket connected")

    {:noreply, socket}
  end

  @impl true
  def handle_event("audio_socket_disconnected", %{"code" => code, "reason" => reason}, socket) do
    socket =
      socket
      |> assign(:socket_connected, false)
      |> assign(:recording, false)
      |> put_flash(:error, "Audio WebSocket disconnected: #{code} - #{reason}")

    {:noreply, socket}
  end

  @impl true
  def handle_event("audio_recording_started", %{"session_id" => _session_id}, socket) do
    socket =
      socket
      |> assign(:recording, true)
      |> put_flash(:info, "Recording started")

    {:noreply, socket}
  end

  @impl true
  def handle_event("audio_recording_stopped", params, socket) do
    total_bytes = params["total_bytes"]

    socket =
      socket
      |> assign(:recording, false)
      |> assign(:total_bytes, total_bytes)
      |> put_flash(:info, "Recording stopped. Total bytes: #{total_bytes}")

    {:noreply, socket}
  end

  @impl true
  def handle_event("unsupported_browser", %{"browser" => browser, "message" => message}, socket) do
    socket =
      socket
      |> put_flash(:error, "Unsupported browser: #{browser}. #{message}")

    {:noreply, socket}
  end

  @impl true
  def handle_event("audio_error", %{"error" => error}, socket) do
    socket =
      socket
      |> assign(:recording, false)
      |> put_flash(:error, "Audio error: #{error}")

    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <div class="mx-auto max-w-2xl px-4 py-8">
        <h1 class="text-3xl font-bold mb-8">{@page_title}</h1>

        <%= if @live_action == :new do %>
          <div class="space-y-4">
            <p class="text-gray-600">Create a new recording session to start capturing audio.</p>
            <button
              phx-click="create_session"
              class="px-4 py-2 bg-blue-600 text-white rounded hover:bg-blue-700"
            >
              Create Session
            </button>
          </div>
        <% else %>
          <div class="space-y-6">
            <div class="bg-gray-100 p-4 rounded">
              <h2 class="font-semibold mb-2">Session Information</h2>
              <p class="text-sm text-gray-600">Session ID: {@session.id}</p>
              <p class="text-sm text-gray-600">
                Status:
                <span class={[
                  @socket_connected && "text-green-600",
                  !@socket_connected && "text-red-600"
                ]}>
                  {if @socket_connected, do: "Connected", else: "Disconnected"}
                </span>
              </p>
              <%= if @total_bytes > 0 do %>
                <p class="text-sm text-gray-600">Total bytes recorded: {@total_bytes}</p>
              <% end %>
            </div>

            <div
              id="audio-recorder"
              phx-hook="AudioRecorder"
              data-session-id={@session.id}
              class="space-y-4"
            >
              <div class="flex gap-4">
                <button
                  phx-click="start_recording"
                  disabled={@recording || !@socket_connected}
                  class={[
                    "px-4 py-2 rounded",
                    @recording ||
                      (!@socket_connected && "bg-gray-300 text-gray-500 cursor-not-allowed"),
                    !@recording && @socket_connected && "bg-green-600 text-white hover:bg-green-700"
                  ]}
                >
                  Start Recording
                </button>

                <button
                  phx-click="stop_recording"
                  disabled={!@recording}
                  class={[
                    "px-4 py-2 rounded",
                    !@recording && "bg-gray-300 text-gray-500 cursor-not-allowed",
                    @recording && "bg-red-600 text-white hover:bg-red-700"
                  ]}
                >
                  Stop Recording
                </button>
              </div>

              <%= if @recording do %>
                <div class="flex items-center gap-2 text-red-600">
                  <div class="w-3 h-3 bg-red-600 rounded-full animate-pulse"></div>
                  <span class="font-semibold">Recording...</span>
                </div>
              <% end %>
            </div>
          </div>
        <% end %>
      </div>
    </Layouts.app>
    """
  end
end
