# .env 파일이 있으면 환경변수로 로드 (로컬 개발/테스트용)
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

ExUnit.start()
