defmodule MediAppsPlatform.Transcriptions.Elements.OpenAISink do
  @moduledoc """
  Membrane Sink that streams audio data to OpenAI Realtime API for transcription.
  Handles audio buffering and chunking for optimal streaming performance.
  """

  use Membrane.Sink

  require Logger

  alias MediAppsPlatform.Transcriptions.OpenAIClient
  alias Membrane.RawAudio

  # ~1MB buffer limit to prevent unbounded memory growth if client dies
  @max_buffer_size 1_000_000

  def_input_pad(:input,
    accepted_format: %RawAudio{sample_format: :s16le, channels: 1, sample_rate: 24_000}
  )

  def_options(
    client_pid: [
      spec: pid(),
      description: "PID of the OpenAI WebSocket client"
    ],
    chunk_duration: [
      spec: Membrane.Time.t(),
      default: Membrane.Time.milliseconds(250),
      description: "Duration of audio chunks to send to OpenAI"
    ]
  )

  @impl true
  def handle_init(_ctx, options) do
    state = %{
      client_pid: options.client_pid,
      chunk_duration: options.chunk_duration,
      buffer: <<>>,
      chunk_size: nil,
      client_dead: false
    }

    {[], state}
  end

  @impl true
  def handle_stream_format(:input, stream_format, _ctx, state) do
    chunk_size = RawAudio.time_to_bytes(state.chunk_duration, stream_format)
    Logger.info("OpenAI sink initialized with chunk size: #{chunk_size} bytes")
    {[], %{state | chunk_size: chunk_size}}
  end

  # Early exit if client is already known to be dead - silently drop data
  @impl true
  def handle_buffer(:input, _buffer, _ctx, %{client_dead: true} = state) do
    {[], state}
  end

  @impl true
  def handle_buffer(:input, buffer, _ctx, state) do
    data = state.buffer <> buffer.payload

    cond do
      not Process.alive?(state.client_pid) ->
        Logger.warning(
          "OpenAI client process is dead, dropping audio data (file recording continues)"
        )

        {[], %{state | client_dead: true, buffer: <<>>}}

      byte_size(data) > @max_buffer_size ->
        Logger.error(
          "Buffer overflow: #{byte_size(data)} bytes exceeds #{@max_buffer_size} limit, dropping data"
        )

        {[], %{state | buffer: <<>>}}

      true ->
        remaining = send_chunks(data, state)
        {[], %{state | buffer: remaining}}
    end
  end

  defp send_chunks(data, state) when byte_size(data) < state.chunk_size do
    data
  end

  defp send_chunks(data, state) do
    <<chunk::binary-size(state.chunk_size), rest::binary>> = data

    if Process.alive?(state.client_pid) do
      OpenAIClient.send_audio(state.client_pid, chunk)
      send_chunks(rest, state)
    else
      # Client died mid-processing - drop remaining data
      # Next handle_buffer call will detect client_dead and log once
      <<>>
    end
  end

  @impl true
  def handle_end_of_stream(:input, _ctx, state) do
    if Process.alive?(state.client_pid) do
      # Send any remaining audio
      if byte_size(state.buffer) > 0 do
        Logger.info("Sending remaining buffer: #{byte_size(state.buffer)} bytes")
        OpenAIClient.send_audio(state.client_pid, state.buffer)
      end

      OpenAIClient.commit_audio(state.client_pid)
      Logger.info("Audio stream ended, buffer committed")
    else
      Logger.warning("OpenAI client process is dead, cannot send remaining audio")
    end

    state = %{state | buffer: <<>>}

    {[], state}
  end
end
