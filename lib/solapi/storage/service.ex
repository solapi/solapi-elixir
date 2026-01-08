defmodule Solapi.Storage.Service do
  @moduledoc """
  파일 업로드 서비스.

  MMS, 카카오, RCS, 문서, FAX 등 다양한 파일 업로드를 지원합니다.
  """

  alias Solapi.Error.ValidationError
  alias Solapi.Http.Client
  alias Solapi.Storage.FileLoader

  @upload_endpoint "/storage/v1/files"

  @file_types [
    "KAKAO",
    "MMS",
    "DOCUMENT",
    "RCS",
    "FAX",
    "ATA",
    "KAKAO_HIGHLIGHT",
    # BMS variants (6종)
    "BMS",
    "BMS_WIDE",
    "BMS_WIDE_MAIN_ITEM_LIST",
    "BMS_WIDE_SUB_ITEM_LIST",
    "BMS_CAROUSEL_FEED_LIST",
    "BMS_CAROUSEL_COMMERCE_LIST"
  ]

  @size_limits %{
    "KAKAO" => 500 * 1024,
    "MMS" => 200 * 1024,
    "DOCUMENT" => 5 * 1024 * 1024,
    "RCS" => 1000 * 1024,
    "FAX" => 20 * 1024 * 1024,
    "ATA" => 500 * 1024,
    "KAKAO_HIGHLIGHT" => 1000 * 1024,
    # BMS variants - 모두 5MB
    "BMS" => 5 * 1024 * 1024,
    "BMS_WIDE" => 5 * 1024 * 1024,
    "BMS_WIDE_MAIN_ITEM_LIST" => 5 * 1024 * 1024,
    "BMS_WIDE_SUB_ITEM_LIST" => 5 * 1024 * 1024,
    "BMS_CAROUSEL_FEED_LIST" => 5 * 1024 * 1024,
    "BMS_CAROUSEL_COMMERCE_LIST" => 5 * 1024 * 1024
  }

  @bms_specs %{
    "BMS" => %{dimensions: "800×400px", aspect_ratio: "2:1 ~ 3:4", link: true},
    "BMS_WIDE" => %{dimensions: "800×600px", aspect_ratio: "2:1 ~ 1:1", link: false},
    "BMS_WIDE_MAIN_ITEM_LIST" => %{dimensions: "400px+ width", aspect_ratio: "2:1", link: false},
    "BMS_WIDE_SUB_ITEM_LIST" => %{dimensions: "400px+ width", aspect_ratio: "1:1", link: false},
    "BMS_CAROUSEL_FEED_LIST" => %{
      dimensions: "800×600px or 800×400px",
      aspect_ratio: "2:1 ~ 3:4",
      link: true
    },
    "BMS_CAROUSEL_COMMERCE_LIST" => %{
      dimensions: "800×600px or 800×400px",
      aspect_ratio: "2:1 ~ 3:4",
      link: true
    }
  }

  @doc """
  파일을 업로드합니다.

  로컬 파일 경로 또는 HTTP(S) URL을 지원합니다.

  ## File Types

    * `"KAKAO"` - 카카오 친구톡 이미지 (최대 500KB)
    * `"MMS"` - MMS 이미지 (최대 200KB)
    * `"DOCUMENT"` - 발신번호 서류 인증용 (최대 5MB)
    * `"RCS"` - RCS 이미지 (최대 1MB)
    * `"FAX"` - FAX 파일 (최대 20MB)
    * `"ATA"` - 알림톡 (최대 500KB)
    * `"KAKAO_HIGHLIGHT"` - 카카오 하이라이트 (최대 1MB)
    * `"BMS"` - BMS 표준 (최대 5MB, 800×400px, 2:1~3:4)
    * `"BMS_WIDE"` - BMS 와이드 (최대 5MB, 800×600px, 2:1~1:1)
    * `"BMS_WIDE_MAIN_ITEM_LIST"` - BMS 메인 아이템 (최대 5MB, 400px+ width, 2:1)
    * `"BMS_WIDE_SUB_ITEM_LIST"` - BMS 서브 아이템 (최대 5MB, 400px+ width, 1:1)
    * `"BMS_CAROUSEL_FEED_LIST"` - BMS 캐러셀 피드 (최대 5MB, 800×600 or 800×400px)
    * `"BMS_CAROUSEL_COMMERCE_LIST"` - BMS 캐러셀 커머스 (최대 5MB, 800×600 or 800×400px)

  ## Options

    * `:name` - 파일 이름 (선택)
    * `:link` - 파일 링크 (선택, 이미지 클릭 시 이동할 URL)

  ## Examples

      # 로컬 파일 업로드
      Solapi.Storage.Service.upload_file("/path/to/image.jpg", "MMS")

      # URL에서 파일 업로드
      Solapi.Storage.Service.upload_file("https://example.com/image.jpg", "KAKAO", link: "https://example.com")

      # 클라이언트 지정
      client = Solapi.Http.Client.new(api_key: "key", api_secret: "secret")
      Solapi.Storage.Service.upload_file(client, "/path/to/image.jpg", "MMS")
  """
  @spec upload_file(String.t(), String.t()) :: {:ok, map()} | {:error, term()}
  def upload_file(file_path, file_type) when is_binary(file_path) and is_binary(file_type) do
    upload_file(file_path, file_type, [])
  end

  @spec upload_file(String.t(), String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def upload_file(file_path, file_type, opts)
      when is_binary(file_path) and is_binary(file_type) and is_list(opts) do
    Client.new() |> do_upload_file(file_path, file_type, opts)
  end

  @spec upload_file(Client.t(), String.t(), String.t()) :: {:ok, map()} | {:error, term()}
  def upload_file(%Client{} = client, file_path, file_type) do
    do_upload_file(client, file_path, file_type, [])
  end

  @spec upload_file(Client.t(), String.t(), String.t(), keyword()) ::
          {:ok, map()} | {:error, term()}
  def upload_file(%Client{} = client, file_path, file_type, opts) do
    do_upload_file(client, file_path, file_type, opts)
  end

  defp do_upload_file(%Client{} = client, file_path, file_type, opts) do
    with {:ok, normalized_type} <- validate_file_type(file_type),
         {:ok, binary} <- FileLoader.load_file(file_path),
         :ok <- validate_file_size(binary, normalized_type),
         normalized_opts <- normalize_options(opts) do
      body = build_request_body(binary, normalized_type, normalized_opts)
      Client.post(client, @upload_endpoint, body)
    end
  end

  @doc """
  지원하는 파일 타입 목록을 반환합니다.
  """
  @spec file_types() :: [String.t()]
  def file_types, do: @file_types

  @doc """
  파일 타입별 크기 제한을 반환합니다.
  """
  @spec size_limits() :: %{String.t() => pos_integer()}
  def size_limits, do: @size_limits

  @doc """
  BMS 타입별 이미지 규격을 반환합니다.
  """
  @spec bms_specs() :: map()
  def bms_specs, do: @bms_specs

  defp validate_file_type(file_type) when is_binary(file_type) do
    normalized = String.upcase(file_type)

    if normalized in @file_types do
      {:ok, normalized}
    else
      {:error,
       ValidationError.new(
         "지원하지 않는 파일 타입입니다: #{file_type}. 지원 타입: #{Enum.join(@file_types, ", ")}",
         field: :file_type
       )}
    end
  end

  defp validate_file_type(_) do
    {:error, ValidationError.new("파일 타입은 문자열이어야 합니다.", field: :file_type)}
  end

  defp validate_file_size(binary, file_type) do
    file_size = byte_size(binary)
    max_size = Map.get(@size_limits, file_type)

    if file_size <= max_size do
      :ok
    else
      {:error,
       ValidationError.new(
         "파일 크기가 제한을 초과했습니다. 최대: #{format_size(max_size)}, 현재: #{format_size(file_size)}",
         field: :file
       )}
    end
  end

  defp normalize_options(opts) when is_list(opts) do
    %{}
    |> maybe_add("name", Keyword.get(opts, :name))
    |> maybe_add("link", Keyword.get(opts, :link))
  end

  defp normalize_options(opts) when is_map(opts) do
    %{}
    |> maybe_add("name", opts[:name] || opts["name"])
    |> maybe_add("link", opts[:link] || opts["link"])
  end

  defp build_request_body(binary, file_type, opts) do
    base64_content = Base.encode64(binary)

    %{
      "file" => base64_content,
      "type" => file_type
    }
    |> Map.merge(opts)
  end

  defp maybe_add(map, _key, nil), do: map
  defp maybe_add(map, key, value), do: Map.put(map, key, value)

  defp format_size(bytes) when bytes >= 1024 * 1024 do
    "#{Float.round(bytes / (1024 * 1024), 2)}MB"
  end

  defp format_size(bytes) when bytes >= 1024 do
    "#{Float.round(bytes / 1024, 2)}KB"
  end

  defp format_size(bytes), do: "#{bytes}B"
end
