defmodule MediAppsPlatform.Sessions.Calculations.MillisecondsToMinutes do
  @moduledoc """
  Calculates the duration of a session in minutes.
  """

  # coveralls-ignore-start
  use Ash.Resource.Calculation
  # coveralls-ignore-stop

  @impl true
  def expression(_opts, _context) do
    expr(
      fragment(
        "? / 60000 || ':' || lpad((? % 60000 / 1000)::text, 2, '0')",
        duration_ms,
        duration_ms
      )
    )
  end
end
