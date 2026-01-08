defmodule Solapi.Auth.HmacTest do
  use ExUnit.Case, async: true

  alias Solapi.Auth.Hmac

  describe "generate/1" do
    test "올바른 형식의 Authorization 헤더를 생성한다" do
      credentials = %{api_key: "test_key", api_secret: "test_secret"}

      header = Hmac.generate(credentials)

      assert String.starts_with?(header, "HMAC-SHA256 ")
      assert String.contains?(header, "apiKey=test_key")
      assert String.contains?(header, "date=")
      assert String.contains?(header, "salt=")
      assert String.contains?(header, "signature=")
    end

    test "salt는 32자이다" do
      credentials = %{api_key: "key", api_secret: "secret"}
      header = Hmac.generate(credentials)

      salt = extract_param(header, "salt")

      assert String.length(salt) == 32
    end

    test "salt는 영숫자만 포함한다" do
      credentials = %{api_key: "key", api_secret: "secret"}
      header = Hmac.generate(credentials)

      salt = extract_param(header, "salt")

      assert Regex.match?(~r/^[0-9a-zA-Z]+$/, salt)
    end

    test "signature는 64자 hex 문자열이다" do
      credentials = %{api_key: "key", api_secret: "secret"}
      header = Hmac.generate(credentials)

      signature = extract_param(header, "signature")

      assert Regex.match?(~r/^[0-9a-f]{64}$/, signature)
    end

    test "date는 ISO 8601 형식이다" do
      credentials = %{api_key: "key", api_secret: "secret"}
      header = Hmac.generate(credentials)

      date = extract_param(header, "date")

      assert {:ok, _, _} = DateTime.from_iso8601(date)
    end

    test "매번 다른 salt가 생성된다" do
      credentials = %{api_key: "key", api_secret: "secret"}

      header1 = Hmac.generate(credentials)
      header2 = Hmac.generate(credentials)

      salt1 = extract_param(header1, "salt")
      salt2 = extract_param(header2, "salt")

      refute salt1 == salt2
    end
  end

  describe "verify/2" do
    test "생성된 헤더를 검증할 수 있다" do
      credentials = %{api_key: "key", api_secret: "secret"}
      header = Hmac.generate(credentials)

      assert Hmac.verify(header, credentials)
    end

    test "잘못된 secret으로는 검증이 실패한다" do
      credentials = %{api_key: "key", api_secret: "secret"}
      header = Hmac.generate(credentials)

      wrong_credentials = %{api_key: "key", api_secret: "wrong_secret"}

      refute Hmac.verify(header, wrong_credentials)
    end

    test "잘못된 형식의 헤더는 검증이 실패한다" do
      credentials = %{api_key: "key", api_secret: "secret"}

      refute Hmac.verify("invalid header", credentials)
    end
  end

  defp extract_param(header, param) do
    regex = Regex.compile!("#{param}=([^,\\s]+)")

    case Regex.run(regex, header) do
      [_, value] -> value
      _ -> nil
    end
  end
end
