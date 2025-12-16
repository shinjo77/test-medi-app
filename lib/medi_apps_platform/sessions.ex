defmodule MediAppsPlatform.Sessions do
  @moduledoc """
  Defines the Sessions domain for audio recording sessions.
  """

  use Ash.Domain,
    otp_app: :medi_apps_platform

  resources do
    resource MediAppsPlatform.Sessions.Session do
      define :get_sessions, action: :read
      define :get_session_by_id, action: :read, get_by: :id
      define :create_session, action: :create
      define :update_session, action: :update
      define :complete_session, action: :complete
      define :fail_session, action: :fail
      define :set_session_transcript, action: :set_transcript
    end

    resource MediAppsPlatform.Sessions.Segment do
      define :get_segment_by_id, action: :read, get_by: :id
      define :create_segment_from_pipeline, action: :create_from_pipeline
      define :update_segment, action: :update
    end
  end
end
