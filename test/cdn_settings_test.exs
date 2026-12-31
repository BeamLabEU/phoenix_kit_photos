defmodule PhoenixKitPhotos.CDNSettingsTest do
  @moduledoc """
  The library settings' CDN tab (`PhoenixKitPhotos.Components.CDNSettings`): what it shows to
  the owner and to everyone else, what it saves, and what it does with a refusal.
  """

  use PhoenixKitPhotos.DataCase, async: false

  import Phoenix.LiveViewTest

  alias PhoenixKit.Modules.Storage.CDN
  alias PhoenixKit.PubSub.Manager
  alias PhoenixKitPhotos.Components.CDNSettings

  @endpoint PhoenixKitPhotos.TestEndpoint
  @form "#test-settings-form"

  setup do
    start_supervised!({Phoenix.PubSub, name: PhoenixKitPhotos.TestPubSub})
    start_supervised!(PhoenixKitPhotos.TestEndpoint)

    n = System.unique_integer([:positive])
    owner = user_fixture("cdn-owner-#{n}@example.com")
    %{owner: owner, library: library_fixture(owner)}
  end

  defp mount_tab(user, library_uuid) do
    {:ok, view, _html} =
      live_isolated(Phoenix.ConnTest.build_conn(), PhoenixKitPhotos.SettingsLive,
        session: %{"module" => CDNSettings, "scope" => scope_for(user), "library" => library_uuid}
      )

    view
  end

  defp saved(library), do: CDN.preferences(Libraries.get_library(library.uuid))

  test "shows the owner both choices following the site, and the renditions locked", ctx do
    html = ctx.owner |> mount_tab(ctx.library.uuid) |> render()

    assert html =~ "Site default (Off)"

    assert html =~
             ~r/<select[^>]*name="connection".*?<option(?=[^>]*value="inherit")[^>]*selected/s

    assert html =~ ~r/<select[^>]*name="mode".*?<option(?=[^>]*value="inherit")[^>]*selected/s
    assert html =~ ~r/<input[^>]*name="public\[\]"[^>]*value="original"[^>]*disabled/
    assert html =~ ~r/<button[^>]*type="submit"/
  end

  test "choosing the library's own renditions unlocks them, and saves nothing yet", ctx do
    view = mount_tab(ctx.owner, ctx.library.uuid)

    html =
      view
      |> element(@form)
      |> render_change(%{"connection" => "bucket", "mode" => "custom"})

    assert html =~ ~r/<option(?=[^>]*value="bucket")[^>]*selected/
    assert html =~ ~r/<option(?=[^>]*value="custom")[^>]*selected/
    refute html =~ ~r/<input[^>]*name="public\[\]"[^>]*value="original"[^>]*disabled/
    assert %{"connection" => "inherit", "mode" => "inherit"} = saved(ctx.library)
  end

  test "saves the choices, says so, and tells the page", ctx do
    Manager.subscribe("storage:library_settings")
    view = mount_tab(ctx.owner, ctx.library.uuid)
    uuid = ctx.library.uuid

    html =
      view
      |> element(@form)
      |> render_submit(%{"connection" => "bucket", "mode" => "custom", "public" => ["original"]})

    assert html =~ "Saved"

    assert %{"connection" => "bucket", "mode" => "custom", "public" => ["original"]} =
             saved(ctx.library)

    assert_receive {:library_settings_changed, ^uuid}
    assert html =~ ~r/<input[^>]*name="public\[\]"[^>]*value="original"[^>]*checked/
  end

  test "a refusal is said, and what was chosen stays in the form", ctx do
    view = mount_tab(ctx.owner, ctx.library.uuid)

    # As a browser sends them: the boxes are locked until the library has its own list.
    for public <- [[], ["original"]] do
      view
      |> element(@form)
      |> render_change(%{"connection" => "bucket", "mode" => "custom", "public" => public})
    end

    html =
      view
      |> element(@form)
      |> render_submit(%{"connection" => "bucket", "mode" => "custom", "public" => ["no-such"]})

    assert html =~ "Could not save CDN preferences"
    refute html =~ ~r/role="status"/
    assert html =~ ~r/<option(?=[^>]*value="bucket")[^>]*selected/
    assert html =~ ~r/<input[^>]*name="public\[\]"[^>]*value="original"[^>]*checked/
    assert %{"connection" => "inherit", "mode" => "inherit"} = saved(ctx.library)
  end

  test "someone else reads the choices and can change none", ctx do
    other = user_fixture("cdn-other-#{System.unique_integer([:positive])}@example.com")
    member_fixture(ctx.library, other, "contributor")
    view = mount_tab(other, ctx.library.uuid)
    html = render(view)

    assert html =~ "chosen by the library&#39;s owner"
    assert html =~ ~r/<fieldset[^>]*disabled/
    refute html =~ ~r/<button[^>]*type="submit"/

    # A submit sent anyway is ignored here, and core would refuse it too.
    view |> element(@form) |> render_submit(%{"connection" => "bucket", "mode" => "inherit"})
    assert %{"connection" => "inherit"} = saved(ctx.library)

    assert {:error, _} =
             CDN.save_library(scope_for(other), ctx.library.uuid, %{
               "connection" => "bucket",
               "mode" => "inherit"
             })
  end

  test "a library that is gone shows a note, not a form", ctx do
    html = ctx.owner |> mount_tab(Ecto.UUID.generate()) |> render()

    assert html =~ "no longer here"
    refute html =~ "<form"
  end
end
