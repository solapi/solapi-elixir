defmodule Solapi.Storage.FileLoader do
  @moduledoc """
  파일 로딩 유틸리티.

  로컬 파일과 HTTP(S) URL에서 파일을 로드하고 Base64로 인코딩합니다.
  """

  @doc """
  파일을 로드하고 Base64로 인코딩합니다.

  ## Examples

      {:ok, base64} = FileLoader.load_and_encode("/path/to/file.jpg")
      {:ok, base64} = FileLoader.load_and_encode("https://example.com/image.jpg")
  """
  @spec load_and_encode(String.t()) :: {:ok, String.t()} | {:error, term()}
  def load_and_encode(path) when is_binary(path) do
    with {:ok, binary} <- load_file(path) do
      {:ok, Base.encode64(binary)}
    end
  end

  @doc """
  파일을 바이너리로 로드합니다.

  로컬 파일 경로 또는 HTTP(S) URL을 지원합니다.
  """
  @spec load_file(String.t()) :: {:ok, binary()} | {:error, term()}
  def load_file(path) when is_binary(path) do
    if url?(path) do
      load_from_url(path)
    else
      load_from_filesystem(path)
    end
  end

  defp url?(path) do
    String.starts_with?(path, "http://") or String.starts_with?(path, "https://")
  end

  defp load_from_url(url) do
    case Req.get(url, decode_body: false, retry: false) do
      {:ok, %Req.Response{status: status, body: body}} when status in 200..299 ->
        {:ok, body}

      {:ok, %Req.Response{status: status}} ->
        {:error, %{type: :file_load, reason: :http_error, status: status, path: url}}

      {:error, %Req.TransportError{reason: reason}} ->
        {:error, %{type: :file_load, reason: reason, path: url}}

      {:error, reason} ->
        {:error, %{type: :file_load, reason: reason, path: url}}
    end
  end

  defp load_from_filesystem(path) do
    case File.read(path) do
      {:ok, binary} ->
        {:ok, binary}

      {:error, reason} ->
        {:error, %{type: :file_load, reason: reason, path: path}}
    end
  end
end
