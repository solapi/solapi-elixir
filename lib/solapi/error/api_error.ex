defmodule Solapi.Error.ApiError do
  @moduledoc """
  SOLAPI API 에러.
  """

  @type t :: %__MODULE__{
          code: String.t(),
          message: String.t(),
          status: integer()
        }

  defexception [:code, :message, :status]

  @impl true
  def message(%{code: code, message: msg, status: status}) do
    "[#{status}] #{code}: #{msg}"
  end

  @doc """
  HTTP 응답에서 에러를 생성합니다.
  """
  @spec from_response(integer(), map() | String.t()) :: t()
  def from_response(status, %{"errorCode" => code, "errorMessage" => message}) do
    %__MODULE__{
      code: code,
      message: message,
      status: status
    }
  end

  def from_response(status, body) when is_binary(body) do
    %__MODULE__{
      code: "UnknownError",
      message: body,
      status: status
    }
  end

  def from_response(status, _body) do
    %__MODULE__{
      code: "UnknownError",
      message: "Unknown error occurred",
      status: status
    }
  end
end
