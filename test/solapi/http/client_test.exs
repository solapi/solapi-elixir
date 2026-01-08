defmodule Solapi.Http.ClientTest do
  use ExUnit.Case, async: true

  alias Solapi.Http.Client

  setup do
    bypass = Bypass.open()
    {:ok, bypass: bypass, base_url: "http://localhost:#{bypass.port}"}
  end

  describe "new/1" do
    test "클라이언트를 생성한다", %{base_url: base_url} do
      client =
        Client.new(
          api_key: "test_key",
          api_secret: "test_secret",
          base_url: base_url
        )

      assert client.api_key == "test_key"
      assert client.api_secret == "test_secret"
      assert client.base_url == base_url
    end

    test "api_key가 없으면 에러를 발생시킨다" do
      # 테스트 환경 config 임시 제거
      original = Application.get_env(:solapi, :api_key)
      Application.delete_env(:solapi, :api_key)

      assert_raise ArgumentError, ~r/api_key/, fn ->
        Client.new(api_secret: "secret")
      end

      if original, do: Application.put_env(:solapi, :api_key, original)
    end

    test "api_secret이 없으면 에러를 발생시킨다" do
      # 테스트 환경 config 임시 제거
      original = Application.get_env(:solapi, :api_secret)
      Application.delete_env(:solapi, :api_secret)

      assert_raise ArgumentError, ~r/api_secret/, fn ->
        Client.new(api_key: "key")
      end

      if original, do: Application.put_env(:solapi, :api_secret, original)
    end
  end

  describe "post/3" do
    test "성공적인 POST 요청", %{bypass: bypass, base_url: base_url} do
      Bypass.expect(bypass, "POST", "/test", fn conn ->
        assert_auth_header(conn)
        assert_content_type(conn, "application/json")

        {:ok, body, conn} = Plug.Conn.read_body(conn)
        assert Jason.decode!(body) == %{"key" => "value"}

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, ~s({"result": "ok"}))
      end)

      client =
        Client.new(
          api_key: "key",
          api_secret: "secret",
          base_url: base_url
        )

      assert {:ok, %{"result" => "ok"}} = Client.post(client, "/test", %{key: "value"})
    end

    test "API 에러 응답 처리", %{bypass: bypass, base_url: base_url} do
      Bypass.expect(bypass, "POST", "/error", fn conn ->
        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(400, ~s({"errorCode": "BadRequest", "errorMessage": "잘못된 요청"}))
      end)

      client =
        Client.new(
          api_key: "key",
          api_secret: "secret",
          base_url: base_url
        )

      assert {:error, %{status: 400, code: "BadRequest"}} = Client.post(client, "/error", %{})
    end
  end

  describe "get/2" do
    test "성공적인 GET 요청", %{bypass: bypass, base_url: base_url} do
      Bypass.expect(bypass, "GET", "/data", fn conn ->
        assert_auth_header(conn)

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, ~s({"items": [1, 2, 3]}))
      end)

      client =
        Client.new(
          api_key: "key",
          api_secret: "secret",
          base_url: base_url
        )

      assert {:ok, %{"items" => [1, 2, 3]}} = Client.get(client, "/data")
    end
  end

  describe "retry logic" do
    test "503 에러 시 재시도", %{bypass: bypass, base_url: base_url} do
      {:ok, counter} = Agent.start_link(fn -> 0 end)

      Bypass.expect(bypass, fn conn ->
        count = Agent.get_and_update(counter, fn n -> {n + 1, n + 1} end)

        if count < 3 do
          Plug.Conn.resp(conn, 503, "Service Unavailable")
        else
          conn
          |> Plug.Conn.put_resp_content_type("application/json")
          |> Plug.Conn.resp(200, ~s({"status": "ok"}))
        end
      end)

      client =
        Client.new(
          api_key: "key",
          api_secret: "secret",
          base_url: base_url,
          retry_count: 3
        )

      assert {:ok, %{"status" => "ok"}} = Client.get(client, "/test")
      assert Agent.get(counter, & &1) == 3

      Agent.stop(counter)
    end

    test "재시도 횟수 초과 시 에러 반환", %{bypass: bypass, base_url: base_url} do
      Bypass.expect(bypass, fn conn ->
        Plug.Conn.resp(conn, 503, "Service Unavailable")
      end)

      client =
        Client.new(
          api_key: "key",
          api_secret: "secret",
          base_url: base_url,
          retry_count: 2
        )

      assert {:error, %{status: 503}} = Client.get(client, "/test")
    end
  end

  defp assert_auth_header(conn) do
    [auth] = Plug.Conn.get_req_header(conn, "authorization")
    assert String.starts_with?(auth, "HMAC-SHA256 ")
  end

  defp assert_content_type(conn, expected) do
    [content_type] = Plug.Conn.get_req_header(conn, "content-type")
    assert String.contains?(content_type, expected)
  end
end
