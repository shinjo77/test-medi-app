defmodule MediAppsPlatformWeb.AudioSocket do
  @moduledoc """
  WebSocket handler for audio streaming.
  Handles binary audio frames from the browser and forwards them to the processing pipeline.
  """

  @behaviour WebSock

  require Logger

  @impl true
  def init(opts) do
    user_id = Map.get(opts, :user_id)
    session = Map.get(opts, :session)

    {:ok, _supervisor_pid, pipeline_pid} =
      MediAppsPlatform.TranscriptionPipeline.start_or_reuse(
        user_id,
        session.id
      )

    Logger.info("AudioSocket initialized - user_id: #{user_id}, session_id: #{session.id}")

    state = %{
      user_id: user_id,
      session: session,
      recording: false,
      bytes_received: 0,
      pipeline_pid: pipeline_pid
    }

    {:reply, :ok, {:text, Jason.encode!(%{type: "ready", session_id: session.id})}, state}
  end

  @impl true
  def handle_in({data, [opcode: :binary]}, state) do
    if state.recording do
      chunk_size = byte_size(data)
      new_bytes_received = state.bytes_received + chunk_size

      Logger.debug(
        "Received audio chunk - session: #{state.session.id}, chunk_size: #{chunk_size} bytes, total: #{new_bytes_received} bytes"
      )

      MediAppsPlatform.TranscriptionPipeline.push_buffer(state.user_id, state.session.id, data)

      {:ok, %{state | bytes_received: new_bytes_received}}
    else
      Logger.warning("Received audio data while not recording - session: #{state.session.id}")

      {:ok, state}
    end
  end

  @impl true
  def handle_in({message, [opcode: :text]}, state) do
    Logger.debug("Received text message - session: #{state.session.id}, message: #{message}")

    case Jason.decode(message) do
      {:ok, %{"type" => "start"} = msg} ->
        Logger.info(
          "Start command received - session: #{state.session.id}, details: #{inspect(msg)}"
        )

        handle_start(state)

      {:ok, %{"type" => "stop"}} ->
        Logger.info("Stop command received - session: #{state.session.id}")
        handle_stop(state)

      {:ok, msg} ->
        Logger.warning(
          "Unknown message type - session: #{state.session.id}, message: #{inspect(msg)}"
        )

        {:ok, state}

      {:error, reason} ->
        Logger.error(
          "Failed to decode message - session: #{state.session.id}, reason: #{inspect(reason)}"
        )

        {:ok, state}
    end
  end

  @impl true
  def handle_info(_message, state) do
    {:ok, state}
  end

  @impl true
  def terminate(reason, state) do
    Logger.info(
      "AudioSocket terminated - session: #{state.session.id}, reason: #{inspect(reason)}, total_bytes: #{state.bytes_received}"
    )

    Membrane.Pipeline.terminate(state.pipeline_pid)

    :ok
  end

  defp handle_start(state) do
    Logger.info("Starting recording - session: #{state.session.id}")
    new_state = %{state | recording: true, bytes_received: 0}
    payload = Jason.encode!(%{type: "started", session_id: state.session.id})
    {:reply, :ok, {:text, payload}, new_state}
  end

  defp handle_stop(state) do
    Logger.info(
      "Stopping recording - session: #{state.session.id}, total_bytes: #{state.bytes_received}"
    )

    new_state = %{state | recording: false}

    payload =
      Jason.encode!(%{
        type: "stopped",
        total_bytes: state.bytes_received,
        session_id: state.session.id
      })

    {:reply, :ok, {:text, payload}, new_state}
  end
end
