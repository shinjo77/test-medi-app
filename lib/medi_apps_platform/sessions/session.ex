defmodule MediAppsPlatform.Sessions.Session do
  @moduledoc """
  Defines the Session resource for audio recording sessions.

  A session represents a recorded doctor/patient encounter. Patient info and
  transcript content are embedded directly in the session, while raw transcription
  segments are stored as a separate related resource.
  """

  use Ash.Resource,
    otp_app: :medi_apps_platform,
    domain: MediAppsPlatform.Sessions,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "sessions"
    repo MediAppsPlatform.Repo
  end

  actions do
    defaults [:read]

    create :create do
      accept [:title, :language, :patient_name, :patient_identifier, :patient_notes]
      primary? true
      change relate_actor(:user)
    end

    update :update do
      accept [
        :title,
        :status,
        :recording_path,
        :patient_name,
        :patient_identifier,
        :patient_notes,
        :transcript_content
      ]
    end

    update :complete do
      accept []
      change set_attribute(:status, :completed)
    end

    update :fail do
      accept []
      change set_attribute(:status, :failed)
    end

    update :set_transcript do
      accept [:transcript_content]
    end
  end

  policies do
    policy action_type(:create) do
      authorize_if actor_present()
    end

    policy action_type(:read) do
      authorize_if relates_to_actor_via(:user)
    end

    policy action_type([:update, :destroy]) do
      authorize_if relates_to_actor_via(:user)
    end
  end

  attributes do
    uuid_v7_primary_key :id

    # Existing field
    attribute :duration_ms, :integer do
      public? true
      allow_nil? false
      default 0
      description "Accumulated audio duration in milliseconds for timing offset"
    end

    # New fields
    attribute :title, :string do
      public? true
      allow_nil? true
    end

    attribute :status, :atom do
      public? true
      allow_nil? false
      default :recording
      constraints one_of: [:recording, :processing, :completed, :failed]
    end

    attribute :language, :string do
      public? true
      allow_nil? false
      default "en"
    end

    attribute :recording_path, :string do
      public? true
      allow_nil? true
    end

    # Embedded patient info
    attribute :patient_name, :string do
      public? true
      allow_nil? true
    end

    attribute :patient_identifier, :string do
      public? true
      allow_nil? true
    end

    attribute :patient_notes, :string do
      public? true
      allow_nil? true
    end

    # Embedded transcript content (assembled from segments)
    attribute :transcript_content, :string do
      public? true
      allow_nil? true
      description "Full transcript text assembled from segments"
    end

    create_timestamp :created_at
    update_timestamp :updated_at
  end

  relationships do
    belongs_to :user, MediAppsPlatform.Accounts.User do
      allow_nil? false
    end

    has_many :segments, MediAppsPlatform.Sessions.Segment
  end

  calculations do
    calculate :duration, :string, MediAppsPlatform.Sessions.Calculations.MillisecondsToMinutes
  end

  aggregates do
    avg :confidence, :segments, :confidence do
      description "Average transcription confidence across all segments"
    end
  end
end
