defmodule Solapi.Storage.ServiceTest do
  use ExUnit.Case, async: true

  alias Solapi.Error.ValidationError
  alias Solapi.Http.Client
  alias Solapi.Storage.Service

  setup do
    bypass = Bypass.open()

    client =
      Client.new(
        api_key: "test_key",
        api_secret: "test_secret",
        base_url: "http://localhost:#{bypass.port}"
      )

    # Create temp file (1KB)
    temp_path = Path.join(System.tmp_dir!(), "test_upload_#{:erlang.unique_integer()}.jpg")
    File.write!(temp_path, String.duplicate("x", 1000))

    on_exit(fn -> File.rm(temp_path) end)

    {:ok, bypass: bypass, client: client, temp_path: temp_path}
  end

  describe "upload_file/4 with client" do
    test "MMS 파일 업로드 성공", %{bypass: bypass, client: client, temp_path: temp_path} do
      Bypass.expect(bypass, "POST", "/storage/v1/files", fn conn ->
        {:ok, body, conn} = Plug.Conn.read_body(conn)
        decoded = Jason.decode!(body)

        assert decoded["type"] == "MMS"
        assert is_binary(decoded["file"])

        response = %{
          "fileId" => "F123",
          "url" => "https://cdn.example.com/file.jpg",
          "type" => "MMS"
        }

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, Jason.encode!(response))
      end)

      result = Service.upload_file(client, temp_path, "MMS")

      assert {:ok, %{"fileId" => "F123"}} = result
    end

    test "KAKAO 파일 업로드 with link", %{bypass: bypass, client: client, temp_path: temp_path} do
      Bypass.expect(bypass, "POST", "/storage/v1/files", fn conn ->
        {:ok, body, conn} = Plug.Conn.read_body(conn)
        decoded = Jason.decode!(body)

        assert decoded["type"] == "KAKAO"
        assert decoded["link"] == "https://example.com"

        response = %{
          "fileId" => "F456",
          "url" => "https://cdn.example.com/file.jpg",
          "type" => "KAKAO"
        }

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, Jason.encode!(response))
      end)

      result = Service.upload_file(client, temp_path, "KAKAO", link: "https://example.com")

      assert {:ok, %{"fileId" => "F456"}} = result
    end

    test "파일 이름 옵션 포함", %{bypass: bypass, client: client, temp_path: temp_path} do
      Bypass.expect(bypass, "POST", "/storage/v1/files", fn conn ->
        {:ok, body, conn} = Plug.Conn.read_body(conn)
        decoded = Jason.decode!(body)

        assert decoded["name"] == "my_image.jpg"

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, ~s({"fileId": "F789"}))
      end)

      result = Service.upload_file(client, temp_path, "MMS", name: "my_image.jpg")

      assert {:ok, %{"fileId" => "F789"}} = result
    end

    test "지원하지 않는 파일 타입 에러", %{client: client, temp_path: temp_path} do
      result = Service.upload_file(client, temp_path, "INVALID")

      assert {:error, %ValidationError{field: :file_type}} = result
    end

    test "파일 크기 초과 에러 (MMS 200KB 제한)", %{client: client} do
      # Create file larger than MMS limit (200KB)
      large_path = Path.join(System.tmp_dir!(), "large_file_#{:erlang.unique_integer()}.jpg")
      File.write!(large_path, String.duplicate("x", 300 * 1024))

      result = Service.upload_file(client, large_path, "MMS")

      assert {:error, %ValidationError{field: :file}} = result

      File.rm!(large_path)
    end

    test "존재하지 않는 파일 에러", %{client: client} do
      result = Service.upload_file(client, "/nonexistent/file.jpg", "MMS")

      assert {:error, %{type: :file_load, reason: :enoent}} = result
    end
  end

  describe "upload_file/3 without client" do
    test "config에서 credentials 사용", %{bypass: bypass, temp_path: temp_path} do
      Application.put_env(:solapi, :api_key, "test_key")
      Application.put_env(:solapi, :api_secret, "test_secret")
      Application.put_env(:solapi, :base_url, "http://localhost:#{bypass.port}")

      on_exit(fn ->
        Application.delete_env(:solapi, :api_key)
        Application.delete_env(:solapi, :api_secret)
        Application.delete_env(:solapi, :base_url)
      end)

      Bypass.expect(bypass, "POST", "/storage/v1/files", fn conn ->
        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, ~s({"fileId": "F789"}))
      end)

      result = Service.upload_file(temp_path, "MMS")

      assert {:ok, %{"fileId" => "F789"}} = result
    end
  end

  describe "file type normalization" do
    test "소문자 파일 타입 허용", %{bypass: bypass, client: client, temp_path: temp_path} do
      Bypass.expect(bypass, "POST", "/storage/v1/files", fn conn ->
        {:ok, body, conn} = Plug.Conn.read_body(conn)
        decoded = Jason.decode!(body)

        # Should be normalized to uppercase
        assert decoded["type"] == "MMS"

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, ~s({"fileId": "F123"}))
      end)

      result = Service.upload_file(client, temp_path, "mms")

      assert {:ok, _} = result
    end

    test "혼합 케이스 파일 타입 허용", %{bypass: bypass, client: client, temp_path: temp_path} do
      Bypass.expect(bypass, "POST", "/storage/v1/files", fn conn ->
        {:ok, body, conn} = Plug.Conn.read_body(conn)
        decoded = Jason.decode!(body)

        assert decoded["type"] == "KAKAO"

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, ~s({"fileId": "F123"}))
      end)

      result = Service.upload_file(client, temp_path, "KaKaO")

      assert {:ok, _} = result
    end
  end

  describe "BMS file types" do
    test "BMS 파일 타입 허용", %{bypass: bypass, client: client, temp_path: temp_path} do
      Bypass.expect(bypass, "POST", "/storage/v1/files", fn conn ->
        {:ok, body, conn} = Plug.Conn.read_body(conn)
        decoded = Jason.decode!(body)

        assert decoded["type"] == "BMS"

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, ~s({"fileId": "F123"}))
      end)

      result = Service.upload_file(client, temp_path, "BMS")

      assert {:ok, _} = result
    end

    test "BMS_WIDE 파일 타입 허용", %{bypass: bypass, client: client, temp_path: temp_path} do
      Bypass.expect(bypass, "POST", "/storage/v1/files", fn conn ->
        {:ok, body, conn} = Plug.Conn.read_body(conn)
        decoded = Jason.decode!(body)

        assert decoded["type"] == "BMS_WIDE"

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, ~s({"fileId": "F123"}))
      end)

      result = Service.upload_file(client, temp_path, "BMS_WIDE")

      assert {:ok, _} = result
    end

    test "BMS_CAROUSEL_COMMERCE_LIST 파일 타입 허용", %{
      bypass: bypass,
      client: client,
      temp_path: temp_path
    } do
      Bypass.expect(bypass, "POST", "/storage/v1/files", fn conn ->
        {:ok, body, conn} = Plug.Conn.read_body(conn)
        decoded = Jason.decode!(body)

        assert decoded["type"] == "BMS_CAROUSEL_COMMERCE_LIST"

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, ~s({"fileId": "F123"}))
      end)

      result = Service.upload_file(client, temp_path, "BMS_CAROUSEL_COMMERCE_LIST")

      assert {:ok, _} = result
    end
  end

  describe "file size limits" do
    test "KAKAO 500KB 제한", %{client: client} do
      # Create file larger than KAKAO limit (500KB)
      large_path = Path.join(System.tmp_dir!(), "kakao_large_#{:erlang.unique_integer()}.jpg")
      File.write!(large_path, String.duplicate("x", 600 * 1024))

      result = Service.upload_file(client, large_path, "KAKAO")

      assert {:error, %ValidationError{field: :file}} = result

      File.rm!(large_path)
    end

    test "FAX 20MB 제한 내 허용", %{bypass: bypass, client: client} do
      # Create file within FAX limit (5MB for test, actual limit is 20MB)
      fax_path = Path.join(System.tmp_dir!(), "fax_#{:erlang.unique_integer()}.pdf")
      File.write!(fax_path, String.duplicate("x", 5 * 1024 * 1024))

      Bypass.expect(bypass, "POST", "/storage/v1/files", fn conn ->
        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, ~s({"fileId": "F123"}))
      end)

      result = Service.upload_file(client, fax_path, "FAX")

      assert {:ok, _} = result

      File.rm!(fax_path)
    end
  end

  describe "helper functions" do
    test "file_types/0 returns all supported types" do
      types = Service.file_types()

      assert "KAKAO" in types
      assert "MMS" in types
      assert "BMS" in types
      assert "BMS_CAROUSEL_COMMERCE_LIST" in types
    end

    test "size_limits/0 returns size limits for all types" do
      limits = Service.size_limits()

      assert limits["KAKAO"] == 500 * 1024
      assert limits["MMS"] == 200 * 1024
      assert limits["FAX"] == 20 * 1024 * 1024
      assert limits["BMS"] == 5 * 1024 * 1024
    end

    test "bms_specs/0 returns BMS specifications" do
      specs = Service.bms_specs()

      assert specs["BMS"][:dimensions] == "800×400px"
      assert specs["BMS"][:link] == true
      assert specs["BMS_WIDE"][:link] == false
    end
  end
end
