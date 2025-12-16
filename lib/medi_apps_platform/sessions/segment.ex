defmodule MediAppsPlatform.Sessions.Segment do
  @moduledoc """
  Raw transcription segment from the transcription API.

  Segments are created as audio is processed (streaming or batch) and contain
  timing information, transcribed text, and optional speaker identification.
  """

  use Ash.Resource,
    otp_app: :medi_apps_platform,
    domain: MediAppsPlatform.Sessions,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "segments"
    repo MediAppsPlatform.Repo

    references do
      reference :session, on_delete: :delete
    end
  end

  actions do
    defaults [:read, :destroy]

    create :create_from_pipeline do
      accept [:start_ms, :end_ms, :text, :speaker, :confidence, :session_id]
    end

    update :update do
      accept [:text, :speaker, :confidence]
    end
  end

  policies do
    bypass action(:create_from_pipeline) do
      authorize_if always()
    end

    policy action_type([:read, :update, :destroy]) do
      authorize_if relates_to_actor_via([:session, :user])
    end
  end

  attributes do
    uuid_v7_primary_key :id

    attribute :start_ms, :integer do
      public? true
      allow_nil? false
      description "Start offset from session start in milliseconds"
    end

    attribute :end_ms, :integer do
      public? true
      allow_nil? false
      description "End offset from session start in milliseconds"
    end

    attribute :text, :string do
      public? true
      allow_nil? false
      description "Transcribed text for this segment"
    end

    attribute :speaker, :string do
      public? true
      allow_nil? true
      description "Speaker identifier if diarization is available"
    end

    attribute :confidence, :float do
      public? true
      allow_nil? true
      description "Transcription confidence score (0-1)"
    end

    create_timestamp :created_at
    update_timestamp :updated_at
  end

  relationships do
    belongs_to :session, MediAppsPlatform.Sessions.Session do
      allow_nil? false
    end
  end
end
