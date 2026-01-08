#!/usr/bin/env elixir

# 카카오 알림톡 발송 예제
# 실행: elixir examples/send_kakao_alimtalk.exs

Mix.install([
  {:solapi, path: Path.join(__DIR__, "..")}
])

api_key = System.get_env("SOLAPI_API_KEY") || raise "SOLAPI_API_KEY 환경변수를 설정하세요"
api_secret = System.get_env("SOLAPI_API_SECRET") || raise "SOLAPI_API_SECRET 환경변수를 설정하세요"

client = Solapi.client(api_key: api_key, api_secret: api_secret)

# 카카오 알림톡 발송
# 주의:
# - pfId: 카카오 비즈니스 채널 ID (SOLAPI에서 연동 필요)
# - templateId: 사전 등록 및 승인된 템플릿 ID
# - variables: 템플릿에 정의된 변수들
message = %{
  # 수신번호 (실제 번호로 변경)
  to: "01012345678",
  # 발신번호, 대체발송 하지 않을 경우 필수사항이 아님
  from: "0212345678",
  kakao_options: %{
    # 카카오 비즈니스 채널 ID
    "pfId" => "KA01PF123456789",
    # 승인된 템플릿 ID
    "templateId" => "KA01TP123456789",
    # 템플릿 변수 (템플릿에 따라 다름)
    "variables" => %{
      "#{name}" => "홍길동",
      "#{order_no}" => "ORD-2024-001",
      "#{product}" => "테스트 상품"
    }
  }
}

IO.puts("""
카카오 알림톡 발송 예제

사전 준비:
1. SOLAPI에서 카카오 비즈니스 채널 연동
2. 알림톡 템플릿 등록 및 승인
3. pfId, templateId를 실제 값으로 교체
4. variables를 템플릿에 맞게 설정

""")

IO.puts("알림톡 발송 중...")

case Solapi.send(client, message) do
  {:ok, response} ->
    IO.puts("발송 성공!")
    IO.inspect(response, label: "응답", pretty: true)

  {:error, error} ->
    IO.puts("발송 실패!")
    IO.inspect(error, label: "에러", pretty: true)
end
