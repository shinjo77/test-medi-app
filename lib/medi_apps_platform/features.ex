defmodule MediAppsPlatform.Features do
  @moduledoc """
  Feature flag helpers for MediAppsPlatform.

  This module provides a thin wrapper around FunWithFlags for convenience.

  ## Usage

      # Global check
      if MediAppsPlatform.Features.enabled?(:new_dashboard) do
        # show new dashboard
      end

      # Enable/disable flags
      MediAppsPlatform.Features.enable(:new_feature)
      MediAppsPlatform.Features.disable(:new_feature)

      # Percentage rollout (25% of actors)
      FunWithFlags.enable(:gradual_rollout, for_percentage_of: {:actors, 0.25})
  """

  @doc """
  Check if a feature flag is enabled globally.

  ## Examples

      Features.enabled?(:new_checkout)
  """
  @spec enabled?(atom()) :: boolean()
  def enabled?(flag_name) when is_atom(flag_name) do
    FunWithFlags.enabled?(flag_name)
  end

  @doc """
  Enable a flag globally.
  """
  @spec enable(atom()) :: {:ok, true} | {:error, any()}
  def enable(flag_name) when is_atom(flag_name) do
    FunWithFlags.enable(flag_name)
  end

  @doc """
  Disable a flag globally.
  """
  @spec disable(atom()) :: {:ok, boolean()} | {:error, any()}
  def disable(flag_name) when is_atom(flag_name) do
    FunWithFlags.disable(flag_name)
  end

  @doc """
  Clear all gates for a flag.
  """
  @spec clear(atom()) :: :ok | {:error, any()}
  def clear(flag_name) when is_atom(flag_name) do
    FunWithFlags.clear(flag_name)
  end
end
