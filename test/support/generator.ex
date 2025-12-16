defmodule MediAppsPlatform.Generator do
  @moduledoc """
  Test data generators using Ash.Generator for creating test fixtures.

  Usage:
      import Ash.Generator
      import MediAppsPlatform.Generator

      # Create a single user
      user = generate(user())

      # Create a user with specific attributes
      admin = generate(user(email: "admin@example.com"))

      # Create a session for a user
      session = generate(session(actor: user))

      # Create multiple segments
      segments = generate_many(segment(session_id: session.id), 3)
  """

  import Ash.Generator

  alias MediAppsPlatform.Accounts.User
  alias MediAppsPlatform.Sessions.Segment
  alias MediAppsPlatform.Sessions.Session

  @doc """
  Generates a user via the :register_with_password action.

  ## Options
    * `:email` - Override the generated email
    * `:password` - Override the default password (default: "Password123!")
    * `:password_confirmation` - Override password confirmation

  ## Examples
      generate(user())
      generate(user(email: "custom@example.com"))
  """
  def user(opts \\ []) do
    defaults = [
      email: sequence(:user_email, &"test-#{&1}@example.com"),
      password: "Password123!",
      password_confirmation: "Password123!"
    ]

    changeset_generator(
      User,
      :register_with_password,
      defaults: defaults,
      authorize?: false,
      overrides: opts
    )
  end

  @doc """
  Generates a session via the :create action.

  Requires an actor (user) to be provided. If not provided, a new user will be
  generated automatically.

  ## Options
    * `:actor` - The user creating the session (will generate one if not provided)
    * `:title` - Session title
    * `:language` - Language code (default: "en")
    * `:patient_name` - Patient's name
    * `:patient_identifier` - Patient identifier (e.g., MRN)
    * `:patient_notes` - Notes about the patient

  ## Examples
      user = generate(user())
      generate(session(actor: user))
      generate(session(actor: user, title: "Morning Consultation"))
  """
  def session(opts \\ []) do
    {actor, opts} = Keyword.pop_lazy(opts, :actor, fn -> generate(user()) end)

    changeset_generator(
      Session,
      :create,
      defaults: [],
      actor: actor,
      overrides: opts
    )
  end

  @doc """
  Generates a segment via the :create_from_pipeline action.

  This action bypasses authorization (for pipeline use), so no actor is needed.
  A session_id is required.

  ## Options
    * `:session_id` - Required. The session this segment belongs to.
    * `:start_ms` - Start time in milliseconds (default: sequential)
    * `:end_ms` - End time in milliseconds (default: start_ms + 1000)
    * `:text` - Transcribed text (default: sequential "Segment N")
    * `:speaker` - Speaker identifier
    * `:confidence` - Confidence score (0.0 - 1.0)

  ## Examples
      generate(segment(session_id: session.id))
      generate(segment(session_id: session.id, text: "Hello", speaker: "Doctor"))
  """
  def segment(opts \\ []) do
    # Generate sequential timing if not provided
    start_ms = Keyword.get(opts, :start_ms, 0)
    end_ms = Keyword.get(opts, :end_ms, start_ms + 1000)

    defaults = [
      start_ms: start_ms,
      end_ms: end_ms,
      text: sequence(:segment_text, &"Segment #{&1}")
    ]

    changeset_generator(
      Segment,
      :create_from_pipeline,
      defaults: defaults,
      overrides: opts
    )
  end
end
