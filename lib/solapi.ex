defmodule Solapi do
  @moduledoc """
  SOLAPI SDK for Elixir.

  SMS, LMS, MMS, 카카오 알림톡/친구톡 등 다양한 메시지 발송을 지원합니다.

  ## 설정

      # config/runtime.exs
      config :solapi,
        api_key: System.get_env("SOLAPI_API_KEY"),
        api_secret: System.get_env("SOLAPI_API_SECRET")

  ## 사용법

      # 단일 메시지 발송
      Solapi.send(%{
        to: "01012345678",
        from: "0212345678",
        text: "안녕하세요!"
      })

      # 다중 메시지 발송
      Solapi.send([
        %{to: "01012345678", from: "0212345678", text: "메시지1"},
        %{to: "01087654321", from: "0212345678", text: "메시지2"}
      ])

  ## 클라이언트 인스턴스 사용

      client = Solapi.client(api_key: "key", api_secret: "secret")
      Solapi.send(client, %{to: "...", from: "...", text: "..."})
  """

  import Kernel, except: [send: 2]

  alias Solapi.Http.Client
  alias Solapi.Message.Service, as: MessageService
  alias Solapi.Storage.Service, as: StorageService

  @type client :: Client.t()
  @type message :: map()
  @type messages :: [message()]
  @type file_type :: String.t()
  @type upload_opts :: keyword()
  @type result :: {:ok, map()} | {:error, term()}

  @doc """
  새로운 클라이언트를 생성합니다.

  ## Options
    * `:api_key` - SOLAPI API 키 (필수)
    * `:api_secret` - SOLAPI API 시크릿 (필수)
    * `:base_url` - API 기본 URL (기본값: "https://api.solapi.com")
    * `:timeout` - 요청 타임아웃 (기본값: 30_000ms)
    * `:retry_count` - 재시도 횟수 (기본값: 3)

  ## Examples

      client = Solapi.client(api_key: "your_key", api_secret: "your_secret")
  """
  @spec client(keyword()) :: client()
  def client(opts \\ []) do
    Client.new(opts)
  end

  @doc """
  메시지를 발송합니다.

  단일 메시지 또는 다중 메시지를 발송할 수 있습니다.

  ## Examples

      # 단일 메시지
      Solapi.send(%{to: "01012345678", from: "0212345678", text: "안녕하세요!"})

      # 다중 메시지
      Solapi.send([
        %{to: "01012345678", from: "0212345678", text: "메시지1"},
        %{to: "01087654321", from: "0212345678", text: "메시지2"}
      ])

      # 클라이언트 지정
      client = Solapi.client(api_key: "key", api_secret: "secret")
      Solapi.send(client, %{to: "...", from: "...", text: "..."})
  """
  @spec send(message() | messages()) :: result()
  def send(message_or_messages) do
    MessageService.send(message_or_messages)
  end

  @spec send(client(), message() | messages()) :: result()
  def send(%Client{} = client, message_or_messages) do
    MessageService.send(client, message_or_messages)
  end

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
    * `"BMS_WIDE_MAIN_ITEM_LIST"` - BMS 메인 아이템 (최대 5MB)
    * `"BMS_WIDE_SUB_ITEM_LIST"` - BMS 서브 아이템 (최대 5MB)
    * `"BMS_CAROUSEL_FEED_LIST"` - BMS 캐러셀 피드 (최대 5MB)
    * `"BMS_CAROUSEL_COMMERCE_LIST"` - BMS 캐러셀 커머스 (최대 5MB)

  ## Options

    * `:name` - 파일 이름 (선택)
    * `:link` - 파일 링크 (선택, 이미지 클릭 시 이동할 URL)

  ## Examples

      # 로컬 파일 업로드
      Solapi.upload_file("/path/to/image.jpg", "MMS")

      # URL에서 파일 업로드
      Solapi.upload_file("https://example.com/image.jpg", "KAKAO", link: "https://example.com")

      # 클라이언트 지정
      client = Solapi.client(api_key: "key", api_secret: "secret")
      Solapi.upload_file(client, "/path/to/image.jpg", "MMS")
  """
  @spec upload_file(String.t(), file_type()) :: result()
  def upload_file(file_path, file_type) do
    StorageService.upload_file(file_path, file_type)
  end

  @spec upload_file(String.t(), file_type(), upload_opts()) :: result()
  def upload_file(file_path, file_type, opts)
      when is_binary(file_path) and is_binary(file_type) and is_list(opts) do
    StorageService.upload_file(file_path, file_type, opts)
  end

  @spec upload_file(client(), String.t(), file_type()) :: result()
  def upload_file(%Client{} = client, file_path, file_type) do
    StorageService.upload_file(client, file_path, file_type)
  end

  @spec upload_file(client(), String.t(), file_type(), upload_opts()) :: result()
  def upload_file(%Client{} = client, file_path, file_type, opts) do
    StorageService.upload_file(client, file_path, file_type, opts)
  end
end
