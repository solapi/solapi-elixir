defmodule SolapiTest do
  use ExUnit.Case, async: true

  setup do
    bypass = Bypass.open()

    client =
      Solapi.client(
        api_key: "test_key",
        api_secret: "test_secret",
        base_url: "http://localhost:#{bypass.port}"
      )

    {:ok, bypass: bypass, client: client}
  end

  describe "client/1" do
    test "클라이언트 생성" do
      client =
        Solapi.client(api_key: "key", api_secret: "secret", base_url: "https://api.solapi.com")

      assert client.api_key == "key"
      assert client.api_secret == "secret"
    end
  end

  describe "send/1" do
    test "Facade를 통한 메시지 발송", %{bypass: bypass} do
      # 기존 설정 저장
      original_base_url = Application.get_env(:solapi, :base_url)
      original_api_key = Application.get_env(:solapi, :api_key)
      original_api_secret = Application.get_env(:solapi, :api_secret)

      # 테스트용 설정
      Application.put_env(:solapi, :base_url, "http://localhost:#{bypass.port}")
      Application.put_env(:solapi, :api_key, "test_key")
      Application.put_env(:solapi, :api_secret, "test_secret")

      Bypass.expect(bypass, "POST", "/messages/v4/send-many/detail", fn conn ->
        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, ~s({"messageId": "M123"}))
      end)

      result =
        Solapi.send(%{
          to: "01012345678",
          from: "0212345678",
          text: "테스트"
        })

      # 설정 복원
      Application.put_env(:solapi, :base_url, original_base_url)
      Application.put_env(:solapi, :api_key, original_api_key)
      Application.put_env(:solapi, :api_secret, original_api_secret)

      assert {:ok, %{"messageId" => "M123"}} = result
    end
  end

  describe "send/2" do
    test "클라이언트를 지정한 메시지 발송", %{bypass: bypass, client: client} do
      Bypass.expect(bypass, "POST", "/messages/v4/send-many/detail", fn conn ->
        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, ~s({"messageId": "M456"}))
      end)

      result =
        Solapi.send(client, %{
          to: "01012345678",
          from: "0212345678",
          text: "테스트"
        })

      assert {:ok, %{"messageId" => "M456"}} = result
    end
  end
end
