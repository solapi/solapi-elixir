defmodule Solapi.Storage.FileLoaderTest do
  use ExUnit.Case, async: true

  alias Solapi.Storage.FileLoader

  describe "load_and_encode/1" do
    test "로컬 파일을 Base64로 인코딩" do
      path = Path.join(System.tmp_dir!(), "test_file_#{:erlang.unique_integer()}.txt")
      content = "test content"
      File.write!(path, content)

      assert {:ok, base64} = FileLoader.load_and_encode(path)
      assert Base.decode64!(base64) == content

      File.rm!(path)
    end

    test "존재하지 않는 파일 에러" do
      assert {:error, %{type: :file_load, reason: :enoent, path: path}} =
               FileLoader.load_and_encode("/nonexistent/path/file.jpg")

      assert path == "/nonexistent/path/file.jpg"
    end
  end

  describe "load_file/1 with local file" do
    test "로컬 파일 로드" do
      path = Path.join(System.tmp_dir!(), "test_file_#{:erlang.unique_integer()}.txt")
      content = "binary content"
      File.write!(path, content)

      assert {:ok, ^content} = FileLoader.load_file(path)

      File.rm!(path)
    end

    test "읽기 권한 없는 파일 에러" do
      path = Path.join(System.tmp_dir!(), "test_file_#{:erlang.unique_integer()}.txt")
      File.write!(path, "content")
      File.chmod!(path, 0o000)

      assert {:error, %{type: :file_load, reason: :eacces, path: ^path}} =
               FileLoader.load_file(path)

      File.chmod!(path, 0o644)
      File.rm!(path)
    end
  end

  describe "load_file/1 with URL" do
    setup do
      bypass = Bypass.open()
      {:ok, bypass: bypass}
    end

    test "HTTP URL에서 파일 로드", %{bypass: bypass} do
      Bypass.expect(bypass, "GET", "/image.jpg", fn conn ->
        Plug.Conn.resp(conn, 200, "binary content")
      end)

      url = "http://localhost:#{bypass.port}/image.jpg"
      assert {:ok, "binary content"} = FileLoader.load_file(url)
    end

    test "HTTPS URL 감지" do
      # HTTPS URL도 URL로 인식되는지 확인
      # 실제 요청은 실패하지만 URL 감지는 성공
      result = FileLoader.load_file("https://invalid.localhost/image.jpg")
      assert {:error, %{type: :file_load, path: "https://invalid.localhost/image.jpg"}} = result
    end

    test "HTTP 404 에러 처리", %{bypass: bypass} do
      Bypass.expect(bypass, "GET", "/notfound.jpg", fn conn ->
        Plug.Conn.resp(conn, 404, "Not Found")
      end)

      url = "http://localhost:#{bypass.port}/notfound.jpg"

      assert {:error, %{type: :file_load, reason: :http_error, status: 404, path: ^url}} =
               FileLoader.load_file(url)
    end

    test "HTTP 500 에러 처리", %{bypass: bypass} do
      Bypass.expect(bypass, "GET", "/error.jpg", fn conn ->
        Plug.Conn.resp(conn, 500, "Internal Server Error")
      end)

      url = "http://localhost:#{bypass.port}/error.jpg"

      assert {:error, %{type: :file_load, reason: :http_error, status: 500, path: ^url}} =
               FileLoader.load_file(url)
    end
  end

  describe "URL vs 로컬 파일 구분" do
    setup do
      bypass = Bypass.open()
      {:ok, bypass: bypass}
    end

    test "http:// 로 시작하면 URL로 처리", %{bypass: bypass} do
      Bypass.expect(bypass, "GET", "/test.jpg", fn conn ->
        Plug.Conn.resp(conn, 200, "url content")
      end)

      url = "http://localhost:#{bypass.port}/test.jpg"
      assert {:ok, "url content"} = FileLoader.load_file(url)
    end

    test "https:// 로 시작하면 URL로 처리 (연결 실패 시 에러 반환)" do
      # HTTPS URL도 URL로 인식되어 네트워크 요청 시도
      result = FileLoader.load_file("https://invalid.localhost.test/image.jpg")

      assert {:error, %{type: :file_load, path: "https://invalid.localhost.test/image.jpg"}} =
               result
    end

    test "일반 경로는 파일로 처리" do
      result = FileLoader.load_file("/some/path/file.jpg")
      assert {:error, %{type: :file_load, reason: :enoent}} = result
    end
  end
end
