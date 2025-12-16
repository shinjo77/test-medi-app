defmodule MediAppsPlatform.Transcriptions.OpenAIClient do
  @moduledoc """
  WebSocket client for OpenAI Realtime API with transcription support.
  """

  use WebSockex
  require Logger

  # Public API

  @doc """
  Starts the WebSocket connection to OpenAI Realtime API.

  ## Parameters
    - user_id: User identifier for registry and PubSub topic
    - session_id: Session identifier for registry and PubSub topic

  ## PubSub Events
  Broadcasts events to topic "transcription:user_id:session_id":
    - {:transcription_completed, transcript, timing_info}
    - {:transcription_failed, error}
    - {:speech_started, start_ms}
    - {:speech_stopped, end_ms, duration}
    - {:openai_error, error}
    - {:openai_disconnected, reason}
  """
  def start_link(user_id, session_id) do
    api_key = Application.get_env(:medi_apps_platform, :openai_api_key)

    case validate_api_key(api_key) do
      :ok ->
        headers = [
          {"Authorization", "Bearer #{api_key}"}
        ]

        topic = "transcription:#{user_id}:#{session_id}"
        url = Application.get_env(:medi_apps_platform, :openai_realtime_url)

        WebSockex.start_link(
          url,
          __MODULE__,
          %{topic: topic, user_id: user_id, session_id: session_id},
          extra_headers: headers
        )

      {:error, reason} ->
        Logger.error("OpenAI client start failed: #{reason}")
        {:error, reason}
    end
  end

  defp validate_api_key(nil) do
    {:error, :missing_api_key}
  end

  defp validate_api_key("") do
    {:error, :empty_api_key}
  end

  defp validate_api_key(_api_key) do
    :ok
  end

  @doc """
  Sends audio data to OpenAI for transcription.
  Audio should be PCM16 at 24kHz mono.
  """
  def send_audio(pid, audio_data) do
    WebSockex.cast(pid, {:send_audio, audio_data})
  end

  @doc """
  Commits the audio buffer, signaling that the current audio segment is complete.
  """
  def commit_audio(pid) do
    WebSockex.cast(pid, :commit_audio)
  end

  @doc """
  Updates the session configuration.
  """
  def send_session_update(pid) do
    WebSockex.cast(pid, :session_update)
  end

  @doc """
  Gracefully closes the WebSocket connection.
  """
  def stop(pid) when is_pid(pid) do
    WebSockex.cast(pid, :close)
  end

  def stop(nil), do: :ok

  # WebSockex Callbacks

  @impl true
  def handle_connect(_conn, state) do
    Logger.info("Connected to OpenAI Realtime API")
    send_session_update(self())

    {:ok, state}
  end

  @impl true
  def handle_frame({:text, msg}, state) do
    case Jason.decode(msg) do
      {:ok, data} ->
        Logger.debug(msg)
        handle_server_event(data, state)

      {:error, _} ->
        Logger.error("Failed to decode message: #{msg}")
        {:ok, state}
    end
  end

  @impl true
  def handle_frame(_frame, state) do
    {:ok, state}
  end

  @impl true
  def handle_disconnect(%{reason: reason}, state) do
    Logger.warning("Disconnected from OpenAI: #{inspect(reason)}")

    Phoenix.PubSub.broadcast(
      MediAppsPlatform.PubSub,
      state.topic,
      {:openai_disconnected, reason}
    )

    {:ok, state}
  end

  @impl true
  def handle_cast(:session_update, state) do
    model = Application.get_env(:medi_apps_platform, :openai_transcription_model)

    session_update = %{
      type: "session.update",
      session: %{
        type: "transcription",
        audio: %{
          input: %{
            transcription: %{
              model: model
            },
            turn_detection: %{
              type: "server_vad",
              threshold: 0.5,
              prefix_padding_ms: 300,
              silence_duration_ms: 500
            }
          }
        }
      }
    }

    {:reply, {:text, Jason.encode!(session_update)}, state}
  end

  @impl true
  def handle_cast({:send_audio, audio_data}, state) do
    # Convert audio to base64
    base64_audio = Base.encode64(audio_data)

    event = %{
      type: "input_audio_buffer.append",
      audio: base64_audio
    }

    {:reply, {:text, Jason.encode!(event)}, state}
  end

  @impl true
  def handle_cast(:commit_audio, state) do
    event = %{type: "input_audio_buffer.commit"}
    {:reply, {:text, Jason.encode!(event)}, state}
  end

  @impl true
  def handle_cast(:close, state) do
    Logger.info("Closing OpenAI WebSocket connection")
    {:stop, :normal, state}
  end

  # Private Functions - Server Event Handlers

  defp handle_server_event(_event, state) do
    # Will be implemented in a follow-up PR
    {:ok, state}
  end
end
