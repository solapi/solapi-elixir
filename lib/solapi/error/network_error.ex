defmodule Solapi.Error.NetworkError do
  @moduledoc """
  네트워크 관련 에러.
  """

  @type t :: %__MODULE__{
          reason: term(),
          retries_exhausted: boolean()
        }

  defexception [:reason, :retries_exhausted]

  @impl true
  def message(%{reason: reason, retries_exhausted: true}) do
    "Network error after retries exhausted: #{inspect(reason)}"
  end

  def message(%{reason: reason}) do
    "Network error: #{inspect(reason)}"
  end

  @spec new(term(), keyword()) :: t()
  def new(reason, opts \\ []) do
    %__MODULE__{
      reason: reason,
      retries_exhausted: Keyword.get(opts, :retries_exhausted, false)
    }
  end
end
