defmodule MediAppsPlatform.Secrets do
  @moduledoc """
  Provides secret configuration for authentication tokens.
  """

  use AshAuthentication.Secret

  def secret_for(
        [:authentication, :tokens, :signing_secret],
        MediAppsPlatform.Accounts.User,
        _opts,
        _context
      ) do
    Application.fetch_env(:medi_apps_platform, :token_signing_secret)
  end
end
