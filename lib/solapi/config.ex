defmodule Solapi.Config do
  @moduledoc """
  SOLAPI 설정 관리.

  ## 설정 방법

  ### config/runtime.exs
      config :solapi,
        api_key: System.get_env("SOLAPI_API_KEY"),
        api_secret: System.get_env("SOLAPI_API_SECRET")

  ### 런타임 설정
      Solapi.Config.put(:api_key, "your_key")
  """

  @app :solapi

  @type config_key :: :api_key | :api_secret | :base_url | :timeout | :retry_count

  @doc """
  모든 설정을 가져옵니다.
  """
  @spec get_all() :: keyword()
  def get_all do
    Application.get_all_env(@app)
  end

  @doc """
  특정 설정 값을 가져옵니다.
  """
  @spec get(config_key(), term()) :: term()
  def get(key, default \\ nil) do
    Application.get_env(@app, key, default)
  end

  @doc """
  설정 값을 설정합니다.
  """
  @spec put(config_key(), term()) :: :ok
  def put(key, value) do
    Application.put_env(@app, key, value)
  end
end
