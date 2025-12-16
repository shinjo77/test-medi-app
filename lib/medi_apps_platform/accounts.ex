defmodule MediAppsPlatform.Accounts do
  @moduledoc """
  Defines the Accounts domain for user and token management.
  """

  use Ash.Domain,
    otp_app: :medi_apps_platform

  resources do
    resource MediAppsPlatform.Accounts.Token
    resource MediAppsPlatform.Accounts.User
  end
end
