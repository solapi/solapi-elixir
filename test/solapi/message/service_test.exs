defmodule Solapi.Message.ServiceTest do
  use ExUnit.Case, async: true

  alias Solapi.Http.Client
  alias Solapi.Message.Service

  setup do
    bypass = Bypass.open()

    client =
      Client.new(
        api_key: "test_key",
        api_secret: "test_secret",
        base_url: "http://localhost:#{bypass.port}"
      )

    {:ok, bypass: bypass, client: client}
  end

  describe "send/2 with client" do
    test "단일 메시지 발송", %{bypass: bypass, client: client} do
      Bypass.expect(bypass, "POST", "/messages/v4/send-many/detail", fn conn ->
        {:ok, body, conn} = Plug.Conn.read_body(conn)
        decoded = Jason.decode!(body)

        # agent 정보 검증
        assert is_map(decoded["agent"])
        assert decoded["agent"]["sdkVersion"] =~ ~r/^elixir\//
        assert decoded["agent"]["osPlatform"] =~ ~r/\| elixir/

        assert length(decoded["messages"]) == 1
        assert hd(decoded["messages"])["to"] == "01012345678"
        assert hd(decoded["messages"])["from"] == "0212345678"
        assert hd(decoded["messages"])["text"] == "테스트 메시지"

        response = %{
          "groupId" => "G123",
          "messageId" => "M456",
          "accountId" => "A789",
          "to" => "01012345678",
          "from" => "0212345678",
          "text" => "테스트 메시지",
          "type" => "SMS",
          "country" => "82",
          "statusCode" => "2000"
        }

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, Jason.encode!(response))
      end)

      result =
        Service.send(client, %{
          to: "01012345678",
          from: "0212345678",
          text: "테스트 메시지"
        })

      assert {:ok, %{"messageId" => "M456"}} = result
    end

    test "다중 메시지 발송", %{bypass: bypass, client: client} do
      Bypass.expect(bypass, "POST", "/messages/v4/send-many/detail", fn conn ->
        {:ok, body, conn} = Plug.Conn.read_body(conn)
        decoded = Jason.decode!(body)

        # agent 정보 검증
        assert is_map(decoded["agent"])
        assert decoded["agent"]["sdkVersion"] =~ ~r/^elixir\//
        assert decoded["agent"]["osPlatform"] =~ ~r/\| elixir/

        assert length(decoded["messages"]) == 2

        response = %{
          "groupId" => "G123",
          "messageId" => "M456"
        }

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, Jason.encode!(response))
      end)

      messages = [
        %{to: "01012345678", from: "0212345678", text: "메시지1"},
        %{to: "01087654321", from: "0212345678", text: "메시지2"}
      ]

      result = Service.send(client, messages)

      assert {:ok, %{"groupId" => "G123"}} = result
    end

    test "빈 메시지 에러", %{client: client} do
      result = Service.send(client, [])

      assert {:error, %Solapi.Error.ValidationError{}} = result
    end

    test "수신번호 없으면 에러", %{client: client} do
      result = Service.send(client, %{from: "0212345678", text: "테스트"})

      assert {:error, %Solapi.Error.ValidationError{}} = result
    end

    test "FAX 메시지 발송 (faxOptions 포함)", %{bypass: bypass, client: client} do
      Bypass.expect(bypass, "POST", "/messages/v4/send-many/detail", fn conn ->
        {:ok, body, conn} = Plug.Conn.read_body(conn)
        decoded = Jason.decode!(body)

        message = hd(decoded["messages"])
        assert message["to"] == "0212345678"
        assert message["from"] == "0312345678"
        assert message["faxOptions"]["fileIds"] == ["file_id_123", "file_id_456"]

        response = %{
          "groupId" => "G_FAX",
          "messageId" => "M_FAX"
        }

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, Jason.encode!(response))
      end)

      result =
        Service.send(client, %{
          to: "0212345678",
          from: "0312345678",
          fax_options: %{fileIds: ["file_id_123", "file_id_456"]}
        })

      assert {:ok, %{"messageId" => "M_FAX"}} = result
    end

    test "음성 메시지 발송 (voiceOptions 포함)", %{bypass: bypass, client: client} do
      Bypass.expect(bypass, "POST", "/messages/v4/send-many/detail", fn conn ->
        {:ok, body, conn} = Plug.Conn.read_body(conn)
        decoded = Jason.decode!(body)

        message = hd(decoded["messages"])
        assert message["to"] == "01012345678"
        assert message["from"] == "0212345678"
        assert message["text"] == "음성 메시지 테스트입니다."
        assert message["voiceOptions"]["voiceType"] == "FEMALE"

        response = %{
          "groupId" => "G_VOICE",
          "messageId" => "M_VOICE"
        }

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, Jason.encode!(response))
      end)

      result =
        Service.send(client, %{
          to: "01012345678",
          from: "0212345678",
          text: "음성 메시지 테스트입니다.",
          voice_options: %{voiceType: "FEMALE"}
        })

      assert {:ok, %{"messageId" => "M_VOICE"}} = result
    end
  end

  describe "send/1 with config" do
    test "config에서 credentials 사용", %{bypass: bypass} do
      Application.put_env(:solapi, :api_key, "test_key")
      Application.put_env(:solapi, :api_secret, "test_secret")
      Application.put_env(:solapi, :base_url, "http://localhost:#{bypass.port}")

      on_exit(fn ->
        Application.delete_env(:solapi, :api_key)
        Application.delete_env(:solapi, :api_secret)
        Application.delete_env(:solapi, :base_url)
      end)

      Bypass.expect(bypass, "POST", "/messages/v4/send-many/detail", fn conn ->
        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, ~s({"messageId": "M123"}))
      end)

      result =
        Service.send(%{
          to: "01012345678",
          from: "0212345678",
          text: "테스트"
        })

      assert {:ok, %{"messageId" => "M123"}} = result
    end
  end
end
