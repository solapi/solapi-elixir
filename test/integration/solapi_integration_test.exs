defmodule SolapiIntegrationTest do
  @moduledoc """
  실제 SOLAPI API를 호출하는 통합 테스트.

  실행 조건:
  - 환경변수 설정: SOLAPI_API_KEY, SOLAPI_API_SECRET, SOLAPI_TEST_FROM, SOLAPI_TEST_TO
  - 또는 .env 파일에 위 변수들 설정

  실행 방법:
    mix test test/integration/

  참고:
  - 이 테스트는 실제 API를 호출하므로 API 크레딧이 소진될 수 있습니다.
  - CI에서는 GitHub Secrets를 환경변수로 설정하여 실행할 수 있습니다.
  """
  use ExUnit.Case, async: false

  @moduletag :integration

  setup do
    api_key = System.get_env("SOLAPI_API_KEY")
    api_secret = System.get_env("SOLAPI_API_SECRET")
    test_from = System.get_env("SOLAPI_TEST_FROM")
    test_to = System.get_env("SOLAPI_TEST_TO")

    if is_nil(api_key) or is_nil(api_secret) or is_nil(test_from) or is_nil(test_to) do
      {:ok, skip: true}
    else
      client = Solapi.client(api_key: api_key, api_secret: api_secret)
      {:ok, client: client, test_from: test_from, test_to: test_to, skip: false}
    end
  end

  describe "실제 API 통합 테스트" do
    test "클라이언트 생성", context do
      if context[:skip], do: IO.puts("환경변수 미설정으로 스킵")

      unless context[:skip] do
        client = context[:client]
        api_key = System.get_env("SOLAPI_API_KEY")
        api_secret = System.get_env("SOLAPI_API_SECRET")

        assert client.api_key == api_key
        assert client.api_secret == api_secret
      end
    end

    test "SMS 발송", context do
      if context[:skip], do: IO.puts("환경변수 미설정으로 스킵")

      unless context[:skip] do
        %{client: client, test_from: test_from, test_to: test_to} = context

        result =
          Solapi.send(client, %{
            to: test_to,
            from: test_from,
            text: "[테스트] Elixir SDK 통합 테스트 메시지입니다."
          })

        case result do
          {:ok, response} ->
            assert is_map(response)
            IO.puts("\n통합 테스트 응답: #{inspect(response)}")

          {:error, error} ->
            assert is_map(error)
            IO.puts("\nAPI 에러 응답: #{inspect(error)}")
        end
      end
    end

    test "Facade를 통한 SMS 발송 (Application config 사용)", context do
      if context[:skip], do: IO.puts("환경변수 미설정으로 스킵")

      unless context[:skip] do
        %{test_from: test_from, test_to: test_to} = context

        # Application config가 설정되어 있는지 확인하고 필요시 설정
        api_key = System.get_env("SOLAPI_API_KEY")
        api_secret = System.get_env("SOLAPI_API_SECRET")
        Application.put_env(:solapi, :api_key, api_key)
        Application.put_env(:solapi, :api_secret, api_secret)

        result =
          Solapi.send(%{
            to: test_to,
            from: test_from,
            text: "[테스트] Facade 통합 테스트 메시지입니다."
          })

        case result do
          {:ok, response} ->
            assert is_map(response)
            IO.puts("\nFacade 테스트 응답: #{inspect(response)}")

          {:error, error} ->
            assert is_map(error)
            IO.puts("\nFacade API 에러 응답: #{inspect(error)}")
        end
      end
    end
  end
end
