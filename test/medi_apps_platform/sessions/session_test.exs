defmodule MediAppsPlatform.Sessions.SessionTest do
  use MediAppsPlatform.DataCase, async: true

  alias MediAppsPlatform.Sessions

  setup do
    {:ok, user: generate(user())}
  end

  describe "create_session/2" do
    test "creates session with patient info", %{user: user} do
      assert {:ok, session} =
               Sessions.create_session(
                 %{
                   title: "Morning Consultation",
                   patient_name: "John Smith",
                   patient_identifier: "MRN-12345",
                   language: "en"
                 },
                 actor: user
               )

      assert session.title == "Morning Consultation"
      assert session.patient_name == "John Smith"
      assert session.patient_identifier == "MRN-12345"
      assert session.status == :recording
    end

    test "defaults status to :recording", %{user: user} do
      {:ok, session} = Sessions.create_session(%{}, actor: user)
      assert session.status == :recording
    end

    test "defaults language to en", %{user: user} do
      {:ok, session} = Sessions.create_session(%{}, actor: user)
      assert session.language == "en"
    end

    test "requires actor" do
      assert {:error, %Ash.Error.Invalid{}} = Sessions.create_session(%{})
    end
  end

  describe "update_session/2" do
    test "updates session fields", %{user: user} do
      {:ok, session} = Sessions.create_session(%{title: "Original"}, actor: user)

      {:ok, updated} =
        Sessions.update_session(
          session,
          %{title: "Updated", patient_name: "Jane Doe"},
          actor: user
        )

      assert updated.title == "Updated"
      assert updated.patient_name == "Jane Doe"
    end
  end

  describe "complete_session/2" do
    test "updates status to completed", %{user: user} do
      {:ok, session} = Sessions.create_session(%{}, actor: user)

      {:ok, completed} = Sessions.complete_session(session, actor: user)
      assert completed.status == :completed
    end
  end

  describe "fail_session/2" do
    test "updates status to failed", %{user: user} do
      {:ok, session} = Sessions.create_session(%{}, actor: user)

      {:ok, failed} = Sessions.fail_session(session, actor: user)
      assert failed.status == :failed
    end
  end

  describe "set_session_transcript/2" do
    test "updates transcript content", %{user: user} do
      {:ok, session} = Sessions.create_session(%{}, actor: user)

      {:ok, updated} =
        Sessions.set_session_transcript(
          session,
          %{transcript_content: "Doctor: Hello. Patient: Hi."},
          actor: user
        )

      assert updated.transcript_content == "Doctor: Hello. Patient: Hi."
    end
  end

  describe "confidence aggregate" do
    test "computes average confidence from segments", %{user: user} do
      {:ok, session} = Sessions.create_session(%{}, actor: user)

      generate(
        segment(session_id: session.id, start_ms: 0, end_ms: 1000, text: "Hello", confidence: 0.9)
      )

      generate(
        segment(
          session_id: session.id,
          start_ms: 1000,
          end_ms: 2000,
          text: "World",
          confidence: 0.8
        )
      )

      {:ok, session_with_confidence} =
        Sessions.get_session_by_id(session.id, actor: user, load: [:confidence])

      assert_in_delta session_with_confidence.confidence, 0.85, 0.0001
    end

    test "returns nil when no segments have confidence", %{user: user} do
      {:ok, session} = Sessions.create_session(%{}, actor: user)

      {:ok, session_with_confidence} =
        Sessions.get_session_by_id(session.id, actor: user, load: [:confidence])

      assert session_with_confidence.confidence == nil
    end
  end

  describe "authorization" do
    test "user can only read their own sessions", %{user: user1} do
      user2 = generate(user())

      {:ok, session} = Sessions.create_session(%{}, actor: user1)

      assert {:ok, _} = Sessions.get_session_by_id(session.id, actor: user1)
      assert {:error, _} = Sessions.get_session_by_id(session.id, actor: user2)
    end

    test "user can only update their own sessions", %{user: user1} do
      user2 = generate(user())

      {:ok, session} = Sessions.create_session(%{}, actor: user1)

      assert {:error, _} = Sessions.update_session(session, %{title: "Hacked"}, actor: user2)
    end
  end
end
