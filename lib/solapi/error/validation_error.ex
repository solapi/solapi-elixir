defmodule Solapi.Error.ValidationError do
  @moduledoc """
  입력 검증 에러.
  """

  @type t :: %__MODULE__{
          message: String.t(),
          field: atom() | nil
        }

  defexception [:message, :field]

  @impl true
  def message(%{message: msg, field: nil}) do
    msg
  end

  def message(%{message: msg, field: field}) do
    "#{field}: #{msg}"
  end

  @spec new(String.t(), keyword()) :: t()
  def new(message, opts \\ []) do
    %__MODULE__{
      message: message,
      field: Keyword.get(opts, :field)
    }
  end
end
