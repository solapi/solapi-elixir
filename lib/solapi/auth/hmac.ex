defmodule Solapi.Auth.Hmac do
  @moduledoc """
  SOLAPI HMAC-SHA256 인증을 처리합니다.

  ## 인증 헤더 형식
      HMAC-SHA256 apiKey=<api_key>, date=<iso_date>, salt=<salt>, signature=<signature>

  ## 서명 생성 방식
      signature = HMAC-SHA256(api_secret, date + salt)
  """

  @salt_length 32
  @salt_chars ~c"1234567890abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"

  @type credentials :: %{api_key: String.t(), api_secret: String.t()}

  @doc """
  Authorization 헤더 값을 생성합니다.

  ## Examples

      iex> Solapi.Auth.Hmac.generate(%{api_key: "key", api_secret: "secret"})
      "HMAC-SHA256 apiKey=key, date=2024-01-01T00:00:00Z, salt=abc..., signature=..."
  """
  @spec generate(credentials()) :: String.t()
  def generate(%{api_key: api_key, api_secret: api_secret}) do
    salt = generate_salt()
    date = DateTime.utc_now() |> DateTime.to_iso8601()
    signature = compute_signature(api_secret, date, salt)

    "HMAC-SHA256 apiKey=#{api_key}, date=#{date}, salt=#{salt}, signature=#{signature}"
  end

  @doc """
  서명을 검증합니다.
  """
  @spec verify(String.t(), credentials()) :: boolean()
  def verify(auth_header, credentials) do
    with {:ok, parsed} <- parse_header(auth_header),
         expected <- compute_signature(credentials.api_secret, parsed.date, parsed.salt) do
      parsed.signature == expected
    else
      _ -> false
    end
  end

  defp generate_salt do
    for _ <- 1..@salt_length, into: "" do
      <<Enum.random(@salt_chars)>>
    end
  end

  defp compute_signature(api_secret, date, salt) do
    :crypto.mac(:hmac, :sha256, api_secret, date <> salt)
    |> Base.encode16(case: :lower)
  end

  defp parse_header(header) do
    regex = ~r/HMAC-SHA256 apiKey=([^,]+), date=([^,]+), salt=([^,]+), signature=(.+)/

    case Regex.run(regex, header) do
      [_, api_key, date, salt, signature] ->
        {:ok, %{api_key: api_key, date: date, salt: salt, signature: signature}}

      _ ->
        {:error, :invalid_header}
    end
  end
end
