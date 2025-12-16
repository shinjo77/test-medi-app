defmodule MediAppsPlatform.Transcriptions.Elements.OggSourceTest do
  @moduledoc """
  Tests for OggSource Membrane element.

  Tests the source's registration, buffer pushing, and callback logic.
  """

  use ExUnit.Case, async: true

  alias MediAppsPlatform.Transcriptions.Elements.OggSource
  alias Membrane.Buffer
  alias Membrane.RemoteStream

  describe "push_buffer/3" do
    test "returns :error when source is not registered" do
      result = OggSource.push_buffer("nonexistent_user", "nonexistent_session", <<1, 2, 3>>)

      assert result == :error
    end

    test "returns :ok and sends message when source is registered" do
      user_id = "test_user_#{System.unique_integer()}"
      session_id = "test_session_#{System.unique_integer()}"
      audio_data = <<1, 2, 3, 4, 5>>

      # Register this process as the OggSource
      Registry.register(
        MediAppsPlatform.SessionRegistry,
        {OggSource, user_id, session_id},
        self()
      )

      result = OggSource.push_buffer(user_id, session_id, audio_data)

      assert result == :ok
      assert_receive {:push_buffer, ^audio_data}
    end
  end

  describe "ready?/2" do
    test "returns false when source is not registered" do
      result = OggSource.ready?("nonexistent_user", "nonexistent_session")

      assert result == false
    end

    test "returns true when source is registered and process is alive" do
      user_id = "test_user_#{System.unique_integer()}"
      session_id = "test_session_#{System.unique_integer()}"

      # Register this process as the OggSource
      Registry.register(
        MediAppsPlatform.SessionRegistry,
        {OggSource, user_id, session_id},
        self()
      )

      result = OggSource.ready?(user_id, session_id)

      assert result == true
    end

    test "returns false when registered process is dead" do
      user_id = "test_user_#{System.unique_integer()}"
      session_id = "test_session_#{System.unique_integer()}"
      test_pid = self()

      # Spawn a process that registers and signals when ready
      pid =
        spawn(fn ->
          Registry.register(
            MediAppsPlatform.SessionRegistry,
            {OggSource, user_id, session_id},
            self()
          )

          # Signal registration is complete
          send(test_pid, :registered)

          # Wait for stop signal
          receive do
            :stop -> :ok
          end
        end)

      # Wait for registration to complete
      assert_receive :registered

      result = OggSource.ready?(user_id, session_id)
      assert result == true

      # Monitor and kill the process
      ref = Process.monitor(pid)
      send(pid, :stop)
      assert_receive {:DOWN, ^ref, :process, ^pid, :normal}

      result = OggSource.ready?(user_id, session_id)

      assert result == false
    end
  end

  describe "handle_init/2" do
    test "initializes state with user_id and session_id" do
      opts = %{user_id: "user_123", session_id: "session_456"}

      {actions, state} = OggSource.handle_init(%{}, opts)

      assert actions == []
      assert state.user_id == "user_123"
      assert state.session_id == "session_456"
    end
  end

  describe "handle_info/3" do
    test "converts push_buffer message to Membrane buffer action" do
      payload = <<1, 2, 3, 4, 5>>
      state = %{user_id: "user", session_id: "session"}

      {actions, new_state} = OggSource.handle_info({:push_buffer, payload}, %{}, state)

      assert [{:buffer, {:output, %Buffer{payload: ^payload}}}] = actions
      assert new_state == state
    end

    test "ignores unknown messages" do
      state = %{user_id: "user", session_id: "session"}

      {actions, new_state} = OggSource.handle_info(:unknown_message, %{}, state)

      assert actions == []
      assert new_state == state
    end
  end

  describe "handle_playing/2" do
    test "registers source and returns stream format" do
      user_id = "playing_user_#{System.unique_integer()}"
      session_id = "playing_session_#{System.unique_integer()}"
      state = %{user_id: user_id, session_id: session_id}

      {actions, new_state} = OggSource.handle_playing(%{}, state)

      # Verify stream format action
      assert [{:stream_format, {:output, %RemoteStream{type: :bytestream}}}] = actions
      assert new_state == state

      # Verify registration occurred
      assert [{pid, _}] =
               Registry.lookup(MediAppsPlatform.SessionRegistry, {OggSource, user_id, session_id})

      assert pid == self()
    end
  end

  describe "handle_terminate_request/2" do
    test "unregisters source and returns terminate action" do
      user_id = "term_user_#{System.unique_integer()}"
      session_id = "term_session_#{System.unique_integer()}"
      state = %{user_id: user_id, session_id: session_id}

      # First register
      Registry.register(
        MediAppsPlatform.SessionRegistry,
        {OggSource, user_id, session_id},
        self()
      )

      # Verify registered
      assert [{_, _}] =
               Registry.lookup(MediAppsPlatform.SessionRegistry, {OggSource, user_id, session_id})

      # Call terminate request
      {actions, new_state} = OggSource.handle_terminate_request(%{}, state)

      assert [{:terminate, :normal}] = actions
      assert new_state == state

      # Verify unregistered
      assert [] ==
               Registry.lookup(MediAppsPlatform.SessionRegistry, {OggSource, user_id, session_id})
    end
  end
end
