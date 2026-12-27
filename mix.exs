defmodule SkeletonPhoenixLiveView.MixProject do
  use Mix.Project

  @version "1.0.1"
  @source_url "https://github.com/skeleton-elixir/skeleton_phoenix_live_view"
  @maintainers [
    "Diego Nogueira",
    "Jhonathas Matos"
  ]

  def project do
    [
      name: "SkeletonPhoenixLiveView",
      app: :skeleton_phoenix_live_view,
      version: @version,
      elixir: "~> 1.8",
      elixirc_paths: elixirc_paths(Mix.env()),
      package: package(),
      source_url: @source_url,
      description: description(),
      maintainers: @maintainers,
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      docs: docs(),
      test_coverage: [tool: ExCoveralls]
    ] ++ legacy_cli_config()
  end

  # Elixir >= 1.15 reads the preferred environments from here.
  def cli do
    [preferred_envs: preferred_envs()]
  end

  # Earlier versions ignore `cli/0` and use the key in `project/0`, which
  # Elixir 1.19+ marks as deprecated.
  defp legacy_cli_config do
    if Version.match?(System.version(), "< 1.15.0") do
      [preferred_cli_env: preferred_envs()]
    else
      []
    end
  end

  defp preferred_envs do
    [
      coveralls: :test,
      "coveralls.detail": :test,
      "coveralls.post": :test,
      "coveralls.html": :test
    ]
  end

  defp docs do
    [
      main: "readme",
      extras: [
        "README.md",
        {"README.pt-BR.md", title: "Leia-me (Português)", filename: "readme-pt-br"},
        "CHANGELOG.md",
        {"CHANGELOG.pt-BR.md", title: "Changelog (Português)", filename: "changelog-pt-br"},
        "LICENSE"
      ],
      source_ref: "master"
    ]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger]
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      {:phoenix_live_view, ">= 0.17.0"},
      {:floki, ">= 0.34.0", only: :test},
      {:ex_doc, ">= 0.0.0", only: :dev, runtime: false},
      {:credo, "~> 1.6", only: [:dev, :test], runtime: false},
      {:excoveralls, "~> 0.15", only: :test}
    ]
  end

  defp description() do
    "Skeleton Phoenix Live View makes it easier to build LiveViews in your application,
    letting you keep your methods lean and self-explanatory."
  end

  defp elixirc_paths(:test), do: ["lib", "test/app", "test/app_web"]
  defp elixirc_paths(_), do: ["lib"]

  defp package do
    [
      maintainers: @maintainers,
      licenses: ["MIT"],
      files:
        ~w(lib skills CHANGELOG.md CHANGELOG.pt-BR.md LICENSE mix.exs README.md README.pt-BR.md),
      links: %{
        "GitHub" => @source_url,
        "Changelog" => "#{@source_url}/blob/master/CHANGELOG.md"
      }
    ]
  end
end
