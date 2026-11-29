defmodule PhoenixKitPhotos.Components.CDNSettings do
  @moduledoc """
  A library's CDN delivery (`PhoenixKit.Modules.Storage.CDN`): whether its files go out through
  the CDN mappings of the buckets that serve them, and which renditions do. Each of the two
  follows the site's default until the owner chooses otherwise. For the library settings' tabs
  (`config :phoenix_kit, :library_settings_components`); it shows the choices read-only to
  someone who may not change them, and core checks again when it saves.

      <.live_component
        module={PhoenixKitPhotos.Components.CDNSettings}
        id="cdn"
        library_uuid={library_uuid}
        auth={scope}
      />

  Nothing is saved until the form is submitted. A saved choice is announced on
  `storage:library_settings` like the viewer's, so an open library page reads it again.
  """

  use Phoenix.LiveComponent
  use Gettext, backend: PhoenixKitPhotos.Gettext

  alias PhoenixKit.Modules.Storage.{CDN, Libraries, Library, VariantSets}
  alias PhoenixKit.PubSub.Manager
  alias PhoenixKitWeb.Live.Modules.Storage.CDNSettings, as: CoreCDNSettings

  @impl true
  def update(assigns, socket) do
    {:ok,
     socket
     |> assign(:id, assigns.id)
     |> assign(:library_uuid, assigns.library_uuid)
     |> assign(:auth, assigns.auth)
     |> assign(saved: false, error: nil)
     |> load()}
  end

  # The library as it is saved. One that is gone (deleted while its settings were open) has
  # nothing to choose.
  defp load(socket) do
    case Libraries.get_library(socket.assigns.library_uuid) do
      %Library{} = library ->
        set = VariantSets.set_uuid_for(library)

        assign(socket,
          found?: true,
          editable?: CDN.owner?(socket.assigns.auth, library),
          policy: CDN.preferences(library),
          rows: CDN.rows(set),
          defaults: CDN.site_renditions(set),
          site: CDN.site_connection()
        )

      _ ->
        assign(socket,
          found?: false,
          editable?: false,
          policy: %{},
          rows: [],
          defaults: [],
          site: "off"
        )
    end
  end

  # What the form shows while it is being filled in. Leaving the site's renditions for the
  # library's own starts from the site's, so the owner changes a list and does not rebuild it.
  @impl true
  def handle_event("change", params, %{assigns: %{editable?: true, policy: policy}} = socket) do
    public =
      if policy["mode"] == "inherit" and params["mode"] == "custom",
        do: socket.assigns.defaults,
        else: chosen(params)

    policy =
      policy
      |> Map.merge(Map.take(params, ["mode", "connection"]))
      |> Map.put("public", public)

    {:noreply, assign(socket, policy: policy, saved: false, error: nil)}
  end

  def handle_event("save", params, %{assigns: %{editable?: true}} = socket) do
    case CDN.save_library(socket.assigns.auth, socket.assigns.library_uuid, params) do
      {:ok, _library} ->
        Manager.broadcast(
          "storage:library_settings",
          {:library_settings_changed, socket.assigns.library_uuid}
        )

        {:noreply, socket |> load() |> assign(saved: true, error: nil)}

      # What was chosen stays in the form: the person corrects it, and does not start again.
      {:error, _reason} ->
        {:noreply, assign(socket, saved: false, error: gettext("Could not save CDN preferences"))}
    end
  end

  def handle_event(_event, _params, socket), do: {:noreply, socket}

  defp chosen(%{"public" => ids}) when is_list(ids), do: Enum.filter(ids, &is_binary/1)
  defp chosen(_params), do: []

  defp connection_name("bucket"), do: gettext("Use bucket mappings")
  defp connection_name(_off), do: gettext("Off")

  @impl true
  def render(assigns) do
    ~H"""
    <div id={@id} class="space-y-4">
      <p :if={!@found?} class="text-sm text-base-content/60">
        {gettext("This library is no longer here.")}
      </p>

      <form
        :if={@found?}
        id={"#{@id}-form"}
        phx-change="change"
        phx-submit="save"
        phx-target={@myself}
        class="space-y-4"
      >
        <p :if={!@editable?} class="text-sm text-base-content/60">
          {gettext("These are chosen by the library's owner.")}
        </p>

        <fieldset class="fieldset" disabled={!@editable?}>
          <label class="fieldset-legend" for={"#{@id}-connection"}>{gettext("CDN delivery")}</label>
          <select id={"#{@id}-connection"} name="connection" class="select">
            <option value="inherit" selected={@policy["connection"] == "inherit"}>
              {gettext("Site default (%{name})", name: connection_name(@site))}
            </option>
            <option value="off" selected={@policy["connection"] == "off"}>
              {connection_name("off")}
            </option>
            <option value="bucket" selected={@policy["connection"] == "bucket"}>
              {connection_name("bucket")}
            </option>
          </select>

          <label class="fieldset-legend" for={"#{@id}-mode"}>{gettext("Renditions")}</label>
          <select id={"#{@id}-mode"} name="mode" class="select">
            <option value="inherit" selected={@policy["mode"] == "inherit"}>
              {gettext("Use site defaults")}
            </option>
            <option value="custom" selected={@policy["mode"] == "custom"}>
              {gettext("Choose renditions")}
            </option>
          </select>

          <CoreCDNSettings.matrix
            rows={@rows}
            selected={if @policy["mode"] == "inherit", do: @defaults, else: @policy["public"]}
            disabled={!@editable? or @policy["mode"] == "inherit"}
          />
        </fieldset>

        <p class="text-sm text-base-content/60">
          {gettext("Delivery currently uses library storage.")}
        </p>

        <div :if={@editable?} class="flex items-center gap-3">
          <button type="submit" class="btn btn-primary btn-sm">{gettext("Save")}</button>
          <span :if={@saved} class="text-sm text-success" role="status">{gettext("Saved")}</span>
          <span :if={@error} class="text-sm text-error" role="alert">{@error}</span>
        </div>
      </form>
    </div>
    """
  end
end
