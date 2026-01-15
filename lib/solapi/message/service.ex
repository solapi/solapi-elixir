defmodule Solapi.Message.Service do
  @moduledoc """
  메시지 발송 서비스.

  SMS, LMS, MMS, 카카오 알림톡/친구톡 등 다양한 메시지 발송을 지원합니다.
  """

  import Kernel, except: [send: 2]

  alias Solapi.Error.ValidationError
  alias Solapi.Http.Client

  @send_endpoint "/messages/v4/send-many/detail"
  @sdk_version Mix.Project.config()[:version]

  @doc """
  메시지를 발송합니다.

  단일 메시지 또는 다중 메시지를 발송할 수 있습니다.
  단일 메시지도 내부적으로 리스트로 변환되어 send-many/detail 엔드포인트로 전송됩니다.

  ## Examples

      # 단일 메시지
      Solapi.Message.Service.send(%{
        to: "01012345678",
        from: "0212345678",
        text: "안녕하세요!"
      })

      # 다중 메시지
      Solapi.Message.Service.send([
        %{to: "01012345678", from: "0212345678", text: "메시지1"},
        %{to: "01087654321", from: "0212345678", text: "메시지2"}
      ])

      # 클라이언트 지정
      client = Solapi.Http.Client.new(api_key: "key", api_secret: "secret")
      Solapi.Message.Service.send(client, %{to: "...", from: "...", text: "..."})
  """
  @spec send(map() | [map()]) :: {:ok, map()} | {:error, term()}
  def send(message_or_messages)
      when is_map(message_or_messages) or is_list(message_or_messages) do
    Client.new() |> send(message_or_messages)
  end

  @spec send(Client.t(), map() | [map()]) :: {:ok, map()} | {:error, term()}
  def send(%Client{} = client, message) when is_map(message) do
    send(client, [message])
  end

  def send(%Client{} = _client, []) do
    {:error, ValidationError.new("메시지가 1건 이상 필요합니다.")}
  end

  def send(%Client{} = client, messages) when is_list(messages) do
    with {:ok, validated} <- validate_messages(messages) do
      body = build_request_body(validated)
      Client.post(client, @send_endpoint, body)
    end
  end

  defp validate_messages(messages) do
    results = Enum.map(messages, &validate_message/1)

    case Enum.find(results, &match?({:error, _}, &1)) do
      nil -> {:ok, Enum.map(results, fn {:ok, msg} -> msg end)}
      error -> error
    end
  end

  defp validate_message(message) do
    if is_nil(message[:to]) and is_nil(message["to"]) do
      {:error, ValidationError.new("수신번호(to)는 필수입니다.", field: :to)}
    else
      {:ok, normalize_message(message)}
    end
  end

  defp normalize_message(message) do
    %{
      "to" => get_field(message, :to, "to"),
      "from" => get_field(message, :from, "from"),
      "text" => get_field(message, :text, "text")
    }
    |> maybe_add("type", get_field(message, :type, "type"))
    |> maybe_add("subject", get_field(message, :subject, "subject"))
    |> maybe_add("imageId", get_field(message, :image_id, "imageId"))
    |> maybe_add("kakaoOptions", get_field(message, :kakao_options, "kakaoOptions"))
    |> maybe_add("rcsOptions", get_field(message, :rcs_options, "rcsOptions"))
    |> maybe_add("customFields", get_field(message, :custom_fields, "customFields"))
    |> maybe_add("faxOptions", get_field(message, :fax_options, "faxOptions"))
    |> maybe_add("voiceOptions", get_field(message, :voice_options, "voiceOptions"))
  end

  defp get_field(message, atom_key, string_key) do
    message[atom_key] || message[string_key]
  end

  defp maybe_add(map, _key, nil), do: map
  defp maybe_add(map, key, value), do: Map.put(map, key, value)

  defp build_request_body(messages) do
    %{
      "agent" => build_agent_info(),
      "messages" => messages
    }
  end

  defp build_agent_info do
    %{
      "sdkVersion" => "elixir/#{@sdk_version}",
      "osPlatform" => get_os_platform()
    }
  end

  defp get_os_platform do
    {_os_family, os_name} = :os.type()
    "#{os_name} | elixir #{System.version()}"
  end
end
