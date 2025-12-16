defmodule MediAppsPlatform.FeaturesTest do
  use MediAppsPlatform.DataCase, async: false

  alias MediAppsPlatform.Features

  setup do
    # Clear any existing flags before each test
    on_exit(fn ->
      Features.clear(:TEST_FEATURE)
    end)

    :ok
  end

  describe "enabled?/1" do
    test "returns false when flag is not set" do
      refute Features.enabled?(:TEST_FEATURE)
    end

    test "returns true when flag is enabled" do
      {:ok, true} = Features.enable(:TEST_FEATURE)
      assert Features.enabled?(:TEST_FEATURE)
    end

    test "returns false when flag is disabled" do
      {:ok, true} = Features.enable(:TEST_FEATURE)
      {:ok, false} = Features.disable(:TEST_FEATURE)
      refute Features.enabled?(:TEST_FEATURE)
    end
  end

  describe "enable/1" do
    test "enables a feature flag" do
      assert {:ok, true} = Features.enable(:TEST_FEATURE)
      assert Features.enabled?(:TEST_FEATURE)
    end

    test "returns ok tuple even if already enabled" do
      {:ok, true} = Features.enable(:TEST_FEATURE)
      assert {:ok, true} = Features.enable(:TEST_FEATURE)
    end
  end

  describe "disable/1" do
    test "disables a feature flag" do
      {:ok, true} = Features.enable(:TEST_FEATURE)
      assert {:ok, false} = Features.disable(:TEST_FEATURE)
      refute Features.enabled?(:TEST_FEATURE)
    end

    test "returns ok tuple even if already disabled" do
      assert {:ok, false} = Features.disable(:TEST_FEATURE)
    end
  end

  describe "clear/1" do
    test "clears all gates for a flag" do
      {:ok, true} = Features.enable(:TEST_FEATURE)
      assert :ok = Features.clear(:TEST_FEATURE)
      refute Features.enabled?(:TEST_FEATURE)
    end

    test "returns ok even if flag was not set" do
      assert :ok = Features.clear(:TEST_FEATURE)
    end
  end
end
