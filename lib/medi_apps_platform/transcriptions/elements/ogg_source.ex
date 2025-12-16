defmodule MediAppsPlatform.Transcriptions.Elements.OggSource do
  @moduledoc """
  Audio source that receives OGG/Opus audio chunks from WebSocket (MediaRecorder).

  Receives data from WebSocket and pushes it to the pipeline using push flow control.
  """

  use Membrane.Source

  require Logger

  alias Membrane.Buffer
  alias Membrane.RemoteStream

  def_output_pad(:output,
    flow_control: :push,
    accepted_format: RemoteStream
  )

  def_options(
    user_id: [
      spec: String.t(),
      description: "User ID for registration"
    ],
    session_id: [
      spec: String.t(),
      description: "Session ID for registration"
    ]
  )

  @doc """
  Pushes audio buffer to the AudioSource process for a given user and session.
  Uses Registry to look up the correct AudioSource process.
  """
  def push_buffer(user_id, session_id, audio_data) when is_binary(audio_data) do
    case Registry.lookup(MediAppsPlatform.SessionRegistry, {__MODULE__, user_id, session_id}) do
      [{pid, _}] ->
        send(pid, {:push_buffer, audio_data})
        :ok

      [] ->
        Logger.warning("AudioSource not found for user #{user_id}, session #{session_id}")
        :error
    end
  end

  @impl true
  def handle_init(_ctx, opts) do
    state = %{
      user_id: opts.user_id,
      session_id: opts.session_id
    }

    {[], state}
  end

  @impl true
  def handle_playing(_ctx, state) do
    # Register this source when pipeline starts playing
    Registry.register(
      MediAppsPlatform.SessionRegistry,
      {__MODULE__, state.user_id, state.session_id},
      self()
    )

    Logger.info("AudioSource registered for user #{state.user_id}, session #{state.session_id}")

    # Send RemoteStream format for OGG chunks
    stream_format = %Membrane.RemoteStream{
      type: :bytestream
    }

    {[stream_format: {:output, stream_format}], state}
  end

  @impl true
  def handle_info({:push_buffer, payload}, _ctx, state) when is_binary(payload) do
    buffer = %Buffer{payload: payload}

    {[buffer: {:output, buffer}], state}
  end

  @impl true
  def handle_info(_msg, _ctx, state) do
    {[], state}
  end

  @impl true
  def handle_terminate_request(_ctx, state) do
    # Unregister from Registry when terminating
    Registry.unregister(
      MediAppsPlatform.SessionRegistry,
      {__MODULE__, state.user_id, state.session_id}
    )

    Logger.info("AudioSource unregistered for user #{state.user_id}, session #{state.session_id}")
    {[terminate: :normal], state}
  end

  @doc """
  Checks if the OggSource for a given user and session is registered and alive.

  Note: This check is not atomic. The process may terminate immediately after
  returning true. Callers should handle the case where operations fail even
  after ready?/2 returns true.
  """
  def ready?(user_id, session_id) do
    case Registry.lookup(MediAppsPlatform.SessionRegistry, {__MODULE__, user_id, session_id}) do
      [{pid, _}] ->
        Process.alive?(pid)

      [] ->
        false
    end
  end
end
