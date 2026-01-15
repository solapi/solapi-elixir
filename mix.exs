defmodule Solapi.MixProject do
  use Mix.Project

  @version "0.1.1"
  @source_url "https://github.com/solapi/solapi-elixir"

  def project do
    [
      app: :solapi,
      version: @version,
      elixir: "~> 1.14",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      name: "Solapi",
      description: "SOLAPI SDK for Elixir - SMS, LMS, MMS, 카카오 알림톡/브랜드 메시지 발송",
      package: package(),
      docs: docs()
    ]
  end

  def application do
    [
      extra_applications: [:logger, :crypto],
      mod: {Solapi.Application, []}
    ]
  end

  defp deps do
    [
      {:req, "~> 0.5"},
      {:jason, "~> 1.4"},
      {:dotenvy, "~> 0.8"},
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:bypass, "~> 2.1", only: :test}
    ]
  end

  defp package do
    [
      maintainers: ["SOLAPI Team"],
      licenses: ["MIT"],
      links: %{
        "GitHub" => @source_url,
        "SOLAPI" => "https://solapi.com"
      },
      files: ~w(lib .formatter.exs mix.exs README.md LICENSE)
    ]
  end

  defp docs do
    [
      main: "readme",
      source_url: @source_url,
      extras: ["README.md"]
    ]
  end
end
