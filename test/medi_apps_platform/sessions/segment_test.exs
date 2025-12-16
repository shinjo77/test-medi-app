defmodule MediAppsPlatform.Sessions.SegmentTest do
  use MediAppsPlatform.DataCase, async: true

  alias MediAppsPlatform.Sessions

  setup do
    {:ok, user: generate(user())}
  end

  describe "create_segment_from_pipeline/1" do
    test "creates segment without actor (system bypass)", %{user: user} do
      {:ok, session} = Sessions.create_session(%{}, actor: user)

      assert {:ok, segment} =
               Sessions.create_segment_from_pipeline(%{
                 session_id: session.id,
                 start_ms: 0,
                 end_ms: 5000,
                 text: "How are you feeling today?",
                 speaker: "Doctor",
                 confidence: 0.95
               })

      assert segment.start_ms == 0
      assert segment.end_ms == 5000
      assert segment.text == "How are you feeling today?"
      assert segment.speaker == "Doctor"
      assert segment.confidence == 0.95
    end

    test "creates segment without optional fields", %{user: user} do
      {:ok, session} = Sessions.create_session(%{}, actor: user)

      assert {:ok, segment} =
               Sessions.create_segment_from_pipeline(%{
                 session_id: session.id,
                 start_ms: 0,
                 end_ms: 1000,
                 text: "Hello"
               })

      assert segment.speaker == nil
      assert segment.confidence == nil
    end

    test "requires start_ms, end_ms, and text", %{user: user} do
      {:ok, session} = Sessions.create_session(%{}, actor: user)

      assert {:error, _} =
               Sessions.create_segment_from_pipeline(%{
                 session_id: session.id,
                 start_ms: 0,
                 end_ms: 1000
               })
    end
  end

  describe "get_segment_by_id/2" do
    test "user can read segment for their session", %{user: user} do
      {:ok, session} = Sessions.create_session(%{}, actor: user)
      segment = generate(segment(session_id: session.id, text: "Test"))

      assert {:ok, fetched} = Sessions.get_segment_by_id(segment.id, actor: user)
      assert fetched.id == segment.id
    end

    test "user cannot read segment for another user's session", %{user: user1} do
      user2 = generate(user())
      {:ok, session} = Sessions.create_session(%{}, actor: user1)
      segment = generate(segment(session_id: session.id, text: "Test"))

      assert {:error, _} = Sessions.get_segment_by_id(segment.id, actor: user2)
    end
  end

  describe "update_segment/2" do
    test "user can update segment for their session", %{user: user} do
      {:ok, session} = Sessions.create_session(%{}, actor: user)
      segment = generate(segment(session_id: session.id, text: "Original"))

      {:ok, updated} =
        Sessions.update_segment(segment, %{text: "Corrected", speaker: "Patient"}, actor: user)

      assert updated.text == "Corrected"
      assert updated.speaker == "Patient"
    end

    test "user cannot update segment for another user's session", %{user: user1} do
      user2 = generate(user())
      {:ok, session} = Sessions.create_session(%{}, actor: user1)
      segment = generate(segment(session_id: session.id, text: "Test"))

      assert {:error, _} = Sessions.update_segment(segment, %{text: "Hacked"}, actor: user2)
    end
  end

  describe "loading segments on session" do
    test "can load segments relationship on session", %{user: user} do
      {:ok, session} = Sessions.create_session(%{}, actor: user)

      generate(segment(session_id: session.id, start_ms: 0, end_ms: 1000, text: "First"))
      generate(segment(session_id: session.id, start_ms: 1000, end_ms: 2000, text: "Second"))

      {:ok, session_with_segments} =
        Sessions.get_session_by_id(session.id, actor: user, load: [:segments])

      assert length(session_with_segments.segments) == 2
    end
  end
end
