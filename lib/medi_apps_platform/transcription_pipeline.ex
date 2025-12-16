defmodule MediAppsPlatform.TranscriptionPipeline do
  @moduledoc """
  Membrane Pipeline for processing OGG/Opus audio from WebSocket.

  Pipeline: AudioSource -> Tee -> [Branch 1, Branch 2]
  - Branch 1: Demux -> Decode Opus -> Send to OpenAI for transcription (24kHz PCM16)
  - Branch 2: Direct write to file (OGG format)
  """

  use Membrane.Pipeline

  alias MediAppsPlatform.Transcriptions.Elements.OggSource

  require Logger

  @doc """
  Starts a pipeline for the given user and session.
  Returns {:ok, supervisor_pid, pipeline_pid} or {:error, reason}.
  """
  def start_link(options) do
    user_id = Keyword.fetch!(options, :user_id)
    session_id = Keyword.fetch!(options, :session_id)

    # Register with a unique key combining user_id and session_id
    Membrane.Pipeline.start_link(
      __MODULE__,
      options,
      name: via_tuple(user_id, session_id)
    )
  end

  @doc """
  Starts a pipeline or returns the existing one if already started.
  """
  def start_or_reuse(user_id, session_id) do
    case start_link(user_id: user_id, session_id: session_id) do
      {:ok, _supervisor_pid, _pipeline_pid} = result ->
        Logger.info("Started new pipeline for user #{user_id}, session #{session_id}")
        result

      {:error, {:already_started, pid}} ->
        Logger.info("Reusing existing pipeline for user #{user_id}, session #{session_id}")
        {:ok, nil, pid}

      {:error, reason} = error ->
        Logger.error("Failed to start pipeline: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Gets the pipeline PID for a given user and session if it exists.
  """
  def whereis(user_id, session_id) do
    case Registry.lookup(MediAppsPlatform.SessionRegistry, {__MODULE__, user_id, session_id}) do
      [{pid, _}] -> {:ok, pid}
      [] -> :error
    end
  end

  @impl true
  def handle_init(_ctx, opts) do
    user_id = Keyword.fetch!(opts, :user_id)
    session_id = Keyword.fetch!(opts, :session_id)
    file_name = Ash.UUIDv7.generate() <> ".ogg"
    file_path = Path.join([user_id, session_id, file_name])

    create_directories(user_id, session_id)

    Logger.info("Starting audio pipeline for session #{session_id}")
    Logger.debug("Recording to file: #{file_path}")

    spec = [
      # Main chain: source -> tee
      child(:audio_source, %OggSource{user_id: user_id, session_id: session_id})
      |> child(:tee, Membrane.Tee.Parallel),
      # Branch 1: transcription
      get_child(:tee)
      |> child(:ogg_demuxer, Membrane.Ogg.Demuxer)
      |> child(:opus_decoder, %Membrane.Opus.Decoder{sample_rate: 24_000})
      |> child(:transcription_sink, Membrane.Fake.Sink),
      # Branch 2: file recording
      get_child(:tee)
      |> child(:file_sink, %Membrane.File.Sink{location: file_path})
    ]

    {[spec: spec], %{file_path: file_path, user_id: user_id, session_id: session_id}}
  end

  def push_buffer(user_id, session_id, audio_data) do
    OggSource.push_buffer(user_id, session_id, audio_data)
  end

  defp via_tuple(user_id, session_id) do
    {:via, Registry, {MediAppsPlatform.SessionRegistry, {__MODULE__, user_id, session_id}}}
  end

  defp create_directories(user_id, session_id) do
    File.mkdir_p!(Path.join([user_id, session_id]))
  end
end
