defmodule Solapi.Http.Client do
  @moduledoc """
  Req 기반 HTTP 클라이언트.

  자동 재시도, JSON 처리, 인증 헤더를 포함합니다.
  """

  alias Solapi.Auth.Hmac

  @default_base_url "https://api.solapi.com"
  @default_timeout 30_000
  @default_retry_count 3
  @retryable_status_codes [503]

  defstruct [:api_key, :api_secret, :base_url, :timeout, :retry_count]

  @type t :: %__MODULE__{
          api_key: String.t(),
          api_secret: String.t(),
          base_url: String.t(),
          timeout: pos_integer(),
          retry_count: non_neg_integer()
        }

  @doc """
  새로운 HTTP 클라이언트를 생성합니다.
  """
  @spec new(keyword()) :: t()
  def new(opts \\ []) do
    config = Solapi.Config.get_all()

    %__MODULE__{
      api_key: get_required(opts, config, :api_key, "api_key"),
      api_secret: get_required(opts, config, :api_secret, "api_secret"),
      base_url: get_optional(opts, config, :base_url, @default_base_url),
      timeout: get_optional(opts, config, :timeout, @default_timeout),
      retry_count: get_optional(opts, config, :retry_count, @default_retry_count)
    }
  end

  defp get_required(opts, config, key, name) do
    opts[key] || config[key] || raise ArgumentError, "#{name} is required"
  end

  defp get_optional(opts, config, key, default) do
    opts[key] || config[key] || default
  end

  @doc """
  GET 요청을 수행합니다.
  """
  @spec get(t(), String.t(), keyword()) :: {:ok, map()} | {:error, map()}
  def get(client, path, opts \\ []) do
    request(client, :get, path, nil, opts)
  end

  @doc """
  POST 요청을 수행합니다.
  """
  @spec post(t(), String.t(), map() | nil, keyword()) :: {:ok, map()} | {:error, map()}
  def post(client, path, body \\ nil, opts \\ []) do
    request(client, :post, path, body, opts)
  end

  @doc """
  PUT 요청을 수행합니다.
  """
  @spec put(t(), String.t(), map(), keyword()) :: {:ok, map()} | {:error, map()}
  def put(client, path, body, opts \\ []) do
    request(client, :put, path, body, opts)
  end

  @doc """
  DELETE 요청을 수행합니다.
  """
  @spec delete(t(), String.t(), keyword()) :: {:ok, map()} | {:error, map()}
  def delete(client, path, opts \\ []) do
    request(client, :delete, path, nil, opts)
  end

  defp request(client, method, path, body, opts, retry_count \\ nil) do
    retry_count = retry_count || client.retry_count
    auth_header = Hmac.generate(%{api_key: client.api_key, api_secret: client.api_secret})

    url = client.base_url <> path

    req_opts =
      [
        method: method,
        url: url,
        headers: [
          {"authorization", auth_header},
          {"content-type", "application/json"}
        ],
        receive_timeout: client.timeout,
        retry: false
      ]
      |> maybe_add_body(body)
      |> Keyword.merge(opts)

    case Req.request(req_opts) do
      {:ok, %Req.Response{status: status, body: response_body}} when status in 200..299 ->
        {:ok, response_body}

      {:ok, %Req.Response{status: status}} when status in @retryable_status_codes ->
        maybe_retry(client, method, path, body, opts, retry_count, status)

      {:ok, %Req.Response{status: status, body: response_body}} ->
        {:error, parse_error(status, response_body)}

      {:error, %Req.TransportError{reason: reason}} ->
        if retryable_error?(reason) do
          maybe_retry(client, method, path, body, opts, retry_count, reason)
        else
          {:error, %{type: :network, reason: reason}}
        end

      {:error, reason} ->
        {:error, %{type: :network, reason: reason}}
    end
  end

  defp maybe_add_body(opts, nil), do: opts
  defp maybe_add_body(opts, body), do: Keyword.put(opts, :json, body)

  defp maybe_retry(client, method, path, body, opts, retry_count, _error) when retry_count > 0 do
    Process.sleep(exponential_backoff(client.retry_count - retry_count))
    request(client, method, path, body, opts, retry_count - 1)
  end

  defp maybe_retry(_client, _method, _path, _body, _opts, _retry_count, status)
       when is_integer(status) do
    {:error, %{type: :api, status: status, code: "ServiceUnavailable"}}
  end

  defp maybe_retry(_client, _method, _path, _body, _opts, _retry_count, reason) do
    {:error, %{type: :network, reason: reason, retries_exhausted: true}}
  end

  defp retryable_error?(reason) when is_atom(reason) do
    reason in [:timeout, :econnrefused, :econnreset, :closed]
  end

  defp retryable_error?(_), do: false

  defp exponential_backoff(attempt) do
    trunc(:math.pow(2, attempt) * 50)
  end

  defp parse_error(status, %{"errorCode" => code, "errorMessage" => message}) do
    %{type: :api, status: status, code: code, message: message}
  end

  defp parse_error(status, body) when is_binary(body) do
    %{type: :api, status: status, code: "UnknownError", message: body}
  end

  defp parse_error(status, _body) do
    %{type: :api, status: status, code: "UnknownError", message: "Unknown error"}
  end
end
