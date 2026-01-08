import Config

# .env 파일이 있으면 환경변수로 로드 (로컬 개발용)
# GitHub Actions에서는 secrets를 환경변수로 설정하므로 .env 파일 없이도 동작
if File.exists?(".env") do
  ".env"
  |> File.read!()
  |> String.split("\n", trim: true)
  |> Enum.each(fn line ->
    case String.split(line, "=", parts: 2) do
      [key, value] ->
        System.put_env(String.trim(key), String.trim(value))

      _ ->
        :ok
    end
  end)
end

# 환경변수가 설정되어 있으면 Application config에 반영 (모든 환경에서)
if api_key = System.get_env("SOLAPI_API_KEY") do
  config :solapi, api_key: api_key
end

if api_secret = System.get_env("SOLAPI_API_SECRET") do
  config :solapi, api_secret: api_secret
end

if base_url = System.get_env("SOLAPI_BASE_URL") do
  config :solapi, base_url: base_url
end
