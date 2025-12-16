defmodule MediAppsPlatform.Sessions.Calculations.MillisecondsToMinutesTest do
  use MediAppsPlatform.DataCase, async: true

  alias MediAppsPlatform.Sessions.Calculations.MillisecondsToMinutes
  alias MediAppsPlatform.Sessions.Session

  describe "expression/2" do
    test "returns an expression without errors" do
      # The expression function should return an Ash expression fragment
      # that calculates minutes and seconds from duration_ms
      assert expr = MillisecondsToMinutes.expression([], %{})

      # Verify the expression is not nil
      refute is_nil(expr)
    end

    test "expression contains duration_ms reference" do
      expr = MillisecondsToMinutes.expression([], %{})

      # Convert expression to string to verify it contains duration_ms
      expr_string = inspect(expr)
      assert expr_string =~ "duration_ms"
    end

    test "expression contains SQL fragment for calculation" do
      expr = MillisecondsToMinutes.expression([], %{})

      # Verify the expression uses a fragment (SQL expression)
      expr_string = inspect(expr)
      assert expr_string =~ "fragment"
    end
  end

  describe "duration calculation integration" do
    setup do
      {:ok, user: generate(user())}
    end

    test "calculates 0:00 for zero milliseconds", %{user: user} do
      {:ok, session} = Ash.create(Session, %{}, actor: user)
      {:ok, session} = Ash.load(session, :duration, actor: user)

      assert session.duration == "0:00"
    end

    test "calculates 1:00 for 60000 milliseconds", %{user: user} do
      {:ok, session} = Ash.create(Session, %{}, actor: user)

      # Update duration_ms directly in database since it's not in the create action
      session_id = session.id

      Repo.update_all(
        from(s in Session, where: s.id == ^session_id),
        set: [duration_ms: 60_000]
      )

      # Re-fetch and load the calculation
      {:ok, session} = Ash.get(Session, session_id, actor: user, load: [:duration])

      assert session.duration == "1:00"
    end

    test "calculates 1:30 for 90000 milliseconds", %{user: user} do
      {:ok, session} = Ash.create(Session, %{}, actor: user)

      session_id = session.id

      Repo.update_all(
        from(s in Session, where: s.id == ^session_id),
        set: [duration_ms: 90_000]
      )

      {:ok, session} = Ash.get(Session, session_id, actor: user, load: [:duration])

      assert session.duration == "1:30"
    end

    test "calculates 10:45 for 645000 milliseconds", %{user: user} do
      {:ok, session} = Ash.create(Session, %{}, actor: user)

      session_id = session.id

      Repo.update_all(
        from(s in Session, where: s.id == ^session_id),
        set: [duration_ms: 645_000]
      )

      {:ok, session} = Ash.get(Session, session_id, actor: user, load: [:duration])

      assert session.duration == "10:45"
    end
  end
end
