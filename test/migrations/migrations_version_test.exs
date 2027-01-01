defmodule PhoenixKitPhotos.MigrationsVersionTest do
  @moduledoc """
  How the chain reads its installed version, through core's
  `PhoenixKit.Migrations.ModuleChain`: a missing table, each marker form, and a
  table without a marker. These are the answers the module's own reader gave
  before it moved to core, so an installed site reads the same version.
  """
  use PhoenixKitPhotos.DataCase, async: false

  alias PhoenixKit.Migrations.ModuleChain.UnreadableError
  alias PhoenixKitPhotos.Migrations, as: Chain
  alias PhoenixKitPhotos.TestRepo, as: VersionRepo

  @moduletag :integration

  @prefix "pk_mc_version_test"
  @table "phoenix_kit_photo_fetches"

  defmodule FailingRepo do
    def query(_sql, _params, _opts), do: {:error, %DBConnection.ConnectionError{message: "down"}}
  end

  defmodule ExitingRepo do
    def query(_sql, _params, _opts), do: exit(:noproc)
  end

  setup do
    VersionRepo.query!("CREATE SCHEMA #{@prefix}")
    :ok
  end

  defp create_version_table(comment) do
    VersionRepo.query!("CREATE TABLE #{@prefix}.#{@table} (id integer)")

    if comment do
      VersionRepo.query!("COMMENT ON TABLE #{@prefix}.#{@table} IS '#{comment}'")
    end
  end

  test "a schema without the version table reads 0" do
    assert Chain.migrated_version_runtime(prefix: @prefix) == 0
    assert Chain.migrated_version_runtime(%{prefix: @prefix}) == 0
  end

  for {comment, expected} <- [
        {nil, 0},
        {"pkphotos_schema:3", 3},
        {"pkphotos_schema:0", 0},
        {"pkphotos_schema:3 ", 0},
        {"3", 0},
        {"not a version", 0}
      ] do
    test "a version table commented #{inspect(comment)} reads #{expected}" do
      create_version_table(unquote(comment))
      assert Chain.migrated_version_runtime(prefix: @prefix) == unquote(expected)
    end
  end

  test "the test database's own install reads the current version" do
    assert Chain.migrated_version_runtime() == Chain.current_version()
  end

  # 0 is "not installed": core's update answers it with a migration whose rollback drops
  # the tables, so a read that failed must not look like one.
  for {name, repo} <- [{"a query error", FailingRepo}, {"an exiting pool", ExitingRepo}] do
    test "#{name} raises instead of reading 0" do
      Application.put_env(:phoenix_kit, :repo, unquote(Module.concat(__MODULE__, repo)))
      on_exit(fn -> Application.put_env(:phoenix_kit, :repo, VersionRepo) end)

      assert_raise UnreadableError, fn -> Chain.migrated_version_runtime() end
    end
  end

  test "an invalid prefix raises instead of reading 0" do
    assert_raise ArgumentError, fn -> Chain.migrated_version_runtime(prefix: "bad prefix") end
  end
end
