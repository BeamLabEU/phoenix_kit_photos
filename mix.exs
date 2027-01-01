defmodule PhoenixKitPhotos.MixProject do
  use Mix.Project

  @version "0.7.0"
  @source_url "https://github.com/BeamLabEU/phoenix_kit_photos"

  def project do
    [
      app: :phoenix_kit_photos,
      version: @version,
      elixir: "~> 1.18",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      aliases: aliases(),
      name: "PhoenixKit Photos",
      description: description(),
      package: package(),
      docs: docs(),
      source_url: @source_url,
      dialyzer: [plt_add_apps: [:phoenix_kit, :mix], ignore_warnings: ".dialyzer_ignore.exs"]
    ]
  end

  def application do
    [extra_applications: [:logger, :phoenix_kit]]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      # PhoenixKit — Storage schemas, Module behaviour, settings, permissions.
      # PHOENIX_KIT_PATH points at a sibling checkout for local core work.
      # Without a checkout: core 3.15.0 or later from Hex (Edit stack's order needs `Stacks.reorder/3`;
      # 3.15.0 for `Date.month_name/2`'s `:in_date` form).
      phoenix_kit_dep(),

      # Phoenix Framework
      {:phoenix, "~> 1.8"},
      {:phoenix_live_view, "~> 1.1"},

      # Database
      {:ecto_sql, "~> 3.10"},
      # The uploader stores files through it (`StoreUploadJob`); PhoenixKit runs it.
      {:oban, "~> 2.20"},

      # Assets & UI
      {:esbuild, "~> 0.10", only: [:dev], runtime: false},

      # Development Tools
      {:ex_doc, ">= 0.0.0", only: :dev, runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},

      # Test Tools
      {:lazy_html, "~> 0.1", only: :test}
    ]
  end

  # The `hex_docs_icon_name:` marker is parsed out of this description by
  # PhoenixKit.KnownPackages to pick the admin catalog icon. Without it the
  # catalog shows the default puzzle piece.
  defp description do
    """
    Photo and video library for PhoenixKit in the spirit of Apple Photos and \
    Google Photos, starting with a scrubbable, virtualized timeline. \
    hex_docs_icon_name: photo
    """
  end

  defp package do
    [
      licenses: ["MIT"],
      # The key must be "GitHub" and the value must contain github.com, or
      # `KnownPackages.github_url_for/2` discards it and falls back to a
      # guessed github.com/BeamLabEU/<package> URL.
      links: %{"GitHub" => @source_url},
      # priv/ carries the prebuilt JS bundle that js_sources/0 declares.
      files: ~w(lib priv mix.exs README.md CHANGELOG.md LICENSE .formatter.exs)
    ]
  end

  defp docs do
    [main: "readme", extras: ["README.md", "CHANGELOG.md"], source_ref: "v#{@version}"]
  end

  defp phoenix_kit_dep do
    case System.get_env("PHOENIX_KIT_PATH") do
      path when is_binary(path) and path != "" ->
        {:phoenix_kit, path: path, override: true}

      _ ->
        {:phoenix_kit, ">= 3.15.0 and < 4.0.0"}
    end
  end

  defp aliases do
    [
      "assets.setup": ["esbuild.install --if-missing"],
      "assets.build": ["esbuild module"],
      "assets.deploy": ["esbuild module --minify"],
      quality: ["format", "credo --strict", "dialyzer"],
      "quality.ci": ["format --check-formatted", "credo --strict", "dialyzer"],
      precommit: [
        "compile --force --warnings-as-errors",
        "deps.unlock --check-unused",
        # Scan for retired Hex deps. Run via `cmd` so Hex bootstraps in a fresh
        # process — the hex.* archive tasks aren't resolvable via Mix.Task.run
        # inside an alias.
        "cmd mix hex.audit",
        "quality.ci",
        # In a process of its own, so it runs in the test env.
        "cmd mix test"
      ]
    ]
  end
end
