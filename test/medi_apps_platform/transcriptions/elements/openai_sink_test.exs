defmodule MediAppsPlatform.Transcriptions.Elements.OpenAISinkTest do
  @moduledoc """
  Tests for OpenAISink Membrane element.

  Tests the sink's buffering and chunking logic by directly invoking
  the callback functions with mock state.
  """

  use ExUnit.Case, async: true

  alias MediAppsPlatform.Transcriptions.Elements.OpenAISink
  alias Membrane.Buffer
  alias Membrane.RawAudio

  describe "handle_init/2" do
    test "initializes state with provided options" do
      client_pid = self()
      chunk_duration = Membrane.Time.milliseconds(250)

      options = %{
        client_pid: client_pid,
        chunk_duration: chunk_duration
      }

      {actions, state} = OpenAISink.handle_init(%{}, options)

      assert actions == []
      assert state.client_pid == client_pid
      assert state.chunk_duration == chunk_duration
      assert state.buffer == <<>>
      assert state.chunk_size == nil
      assert state.client_dead == false
    end
  end

  describe "handle_stream_format/4" do
    test "calculates correct chunk_size for 250ms duration" do
      stream_format = %RawAudio{
        sample_format: :s16le,
        channels: 1,
        sample_rate: 24_000
      }

      state = %{
        client_pid: self(),
        chunk_duration: Membrane.Time.milliseconds(250),
        buffer: <<>>,
        chunk_size: nil,
        client_dead: false
      }

      {_actions, new_state} = OpenAISink.handle_stream_format(:input, stream_format, %{}, state)

      # 250ms at 24kHz, 16-bit mono = 24000 * 0.25 * 2 = 12000 bytes
      assert new_state.chunk_size == 12_000
    end

    test "calculates correct chunk_size for 100ms duration" do
      stream_format = %RawAudio{
        sample_format: :s16le,
        channels: 1,
        sample_rate: 24_000
      }

      state = %{
        client_pid: self(),
        chunk_duration: Membrane.Time.milliseconds(100),
        buffer: <<>>,
        chunk_size: nil,
        client_dead: false
      }

      {_actions, new_state} = OpenAISink.handle_stream_format(:input, stream_format, %{}, state)

      # 100ms at 24kHz, 16-bit mono = 24000 * 0.1 * 2 = 4800 bytes
      assert new_state.chunk_size == 4_800
    end
  end

  describe "handle_buffer/4" do
    setup do
      # Start a process to receive audio messages
      test_pid = self()

      receiver =
        spawn(fn ->
          receive_loop(test_pid)
        end)

      state = %{
        client_pid: receiver,
        chunk_duration: Membrane.Time.milliseconds(100),
        buffer: <<>>,
        chunk_size: 10,
        client_dead: false
      }

      {:ok, state: state, receiver: receiver}
    end

    test "buffers data when under chunk_size", %{state: state} do
      buffer = %Buffer{payload: <<1, 2, 3, 4, 5>>}

      {actions, new_state} = OpenAISink.handle_buffer(:input, buffer, %{}, state)

      assert actions == []
      assert new_state.buffer == <<1, 2, 3, 4, 5>>
    end

    test "sends chunk when buffer reaches chunk_size", %{state: state} do
      # First add some data to buffer
      state = %{state | buffer: <<1, 2, 3, 4, 5>>}
      buffer = %Buffer{payload: <<6, 7, 8, 9, 10>>}

      {actions, new_state} = OpenAISink.handle_buffer(:input, buffer, %{}, state)

      assert actions == []
      # Chunk was sent (first 10 bytes), remaining buffer is empty
      assert new_state.buffer == <<>>
    end

    test "keeps remainder in buffer after sending chunk", %{state: state} do
      # Buffer has 5 bytes, incoming has 8 bytes = 13 total
      # Chunk size is 10, so should send 10 and keep 3
      state = %{state | buffer: <<1, 2, 3, 4, 5>>}
      buffer = %Buffer{payload: <<6, 7, 8, 9, 10, 11, 12, 13>>}

      {_actions, new_state} = OpenAISink.handle_buffer(:input, buffer, %{}, state)

      assert new_state.buffer == <<11, 12, 13>>
    end

    test "accumulates multiple small buffers", %{state: state} do
      buffer1 = %Buffer{payload: <<1, 2>>}
      buffer2 = %Buffer{payload: <<3, 4>>}
      buffer3 = %Buffer{payload: <<5, 6>>}

      {_, state} = OpenAISink.handle_buffer(:input, buffer1, %{}, state)
      {_, state} = OpenAISink.handle_buffer(:input, buffer2, %{}, state)
      {_, state} = OpenAISink.handle_buffer(:input, buffer3, %{}, state)

      assert state.buffer == <<1, 2, 3, 4, 5, 6>>
    end

    test "silently drops data when client_dead is true", %{state: state} do
      state = %{state | client_dead: true, buffer: <<1, 2, 3>>}
      buffer = %Buffer{payload: <<4, 5, 6, 7, 8>>}

      {actions, new_state} = OpenAISink.handle_buffer(:input, buffer, %{}, state)

      assert actions == []
      # Buffer unchanged - data was dropped
      assert new_state.buffer == <<1, 2, 3>>
      assert new_state.client_dead == true
    end

    test "sets client_dead flag when client process dies", %{state: state, receiver: receiver} do
      # Kill the receiver process
      Process.exit(receiver, :kill)
      # Wait for process to die
      :timer.sleep(10)

      buffer = %Buffer{payload: <<1, 2, 3, 4, 5>>}

      {actions, new_state} = OpenAISink.handle_buffer(:input, buffer, %{}, state)

      assert actions == []
      assert new_state.client_dead == true
      assert new_state.buffer == <<>>
    end
  end

  describe "handle_end_of_stream/3" do
    test "flushes remaining buffer" do
      state = %{
        client_pid: self(),
        buffer: <<1, 2, 3, 4, 5>>,
        chunk_size: 10,
        client_dead: false
      }

      {actions, new_state} = OpenAISink.handle_end_of_stream(:input, %{}, state)

      assert actions == []
      assert new_state.buffer == <<>>
    end
  end

  # Helper to receive messages in a spawned process
  defp receive_loop(test_pid) do
    receive do
      msg ->
        send(test_pid, {:received, msg})
        receive_loop(test_pid)
    after
      1000 -> :ok
    end
  end
end
