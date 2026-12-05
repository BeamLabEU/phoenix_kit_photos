defmodule PhoenixKitPhotos.FetchesTest do
  @moduledoc """
  Fetching from a link end to end, against the database and a real local bucket: the
  look, the confirmation, the download and the storing, cancel, retry, one at a time per
  person, logins and housekeeping. yt-dlp and gallery-dl are the fakes in
  `test/support/fake_tools` (they print what the real ones print and make real files),
  so nothing here touches the network. Jobs run in this process (`perform/1`); Oban is
  started in manual testing mode only to take the inserts.
  """
  use PhoenixKitPhotos.DataCase, async: false

  import Ecto.Query

  alias PhoenixKit.Activity.Entry
  alias PhoenixKit.Modules.Storage
  alias PhoenixKit.Modules.Storage.Bucket
  alias PhoenixKit.Modules.Storage.File, as: StorageFile
  alias PhoenixKit.Modules.Storage.FileDetails
  alias PhoenixKit.Modules.Storage.ManualDate
  alias PhoenixKitPhotos.Fetches
  alias PhoenixKitPhotos.Fetches.{Fetch, FetchJob, Item, Notify, ProbeJob, SiteLogin, SiteLogins}

  @buckets_cache :phoenix_kit_buckets_cache
  @tools Path.expand("../support/fake_tools", __DIR__)

  defmodule Host do
    @moduledoc false
    def finished(fetch) do
      if pid = :persistent_term.get({__MODULE__, :pid}, nil),
        do: send(pid, {:finished, fetch.uuid, fetch.status})

      :ok
    end

    def link(fetch), do: "/library/#{fetch.library_uuid}"

    def looked(fetch) do
      if pid = :persistent_term.get({__MODULE__, :pid}, nil),
        do: send(pid, {:looked, fetch.uuid, fetch.status})

      :ok
    end
  end

  setup do
    start_supervised!({Oban, name: Oban, repo: TestRepo, testing: :manual})

    :persistent_term.erase(@buckets_cache)
    n = System.unique_integer([:positive])
    root = Path.join(System.tmp_dir!(), "pk_fetch_bucket_#{n}")
    work = Path.join(System.tmp_dir!(), "pk_fetch_work_#{n}")
    log = Path.join(work, "args.log")
    File.mkdir_p!(work)

    TestRepo.update_all(Bucket, set: [enabled: false])

    {:ok, _} =
      Storage.create_bucket(%{
        name: "fetch-#{n}",
        provider: "local",
        endpoint: root,
        enabled: true,
        priority: 0
      })

    previous = Application.get_env(:phoenix_kit_photos, Fetches)

    Application.put_env(:phoenix_kit_photos, Fetches,
      enabled: true,
      proxy: "http://127.0.0.1:4750",
      yt_dlp: Path.join(@tools, "yt-dlp"),
      gallery_dl: Path.join(@tools, "gallery-dl"),
      js_runtimes: nil,
      work_dir: work,
      stall_s: 600,
      on_finished: {Host, :finished},
      on_looked: {Host, :looked},
      link: {Host, :link}
    )

    System.put_env("FAKE_LOG", log)
    System.put_env("FAKE_MODE", "album")
    :persistent_term.put({Host, :pid}, self())

    on_exit(fn ->
      :persistent_term.erase(@buckets_cache)
      :persistent_term.erase({Host, :pid})

      if previous,
        do: Application.put_env(:phoenix_kit_photos, Fetches, previous),
        else: Application.delete_env(:phoenix_kit_photos, Fetches)

      System.delete_env("FAKE_LOG")
      System.delete_env("FAKE_MODE")
      File.rm_rf(root)
      File.rm_rf(work)
    end)

    owner = confirmed_user_fixture("fetcher-#{n}@example.com")
    library = library_fixture(owner)
    %{n: n, owner: owner, scope: scope_for(owner), library: library, log: log, work: work}
  end

  defp mode(mode), do: System.put_env("FAKE_MODE", mode)

  defp calls(ctx) do
    case File.read(ctx.log) do
      {:ok, text} -> text |> String.split("\n", trim: true) |> Enum.map(&Jason.decode!/1)
      _ -> []
    end
  end

  defp probe!(fetch) do
    assert :ok = ProbeJob.perform(%Oban.Job{args: %{"fetch" => fetch.uuid}})
    TestRepo.get!(Fetch, fetch.uuid)
  end

  defp started!(ctx, url \\ "https://site.example/album/1") do
    assert {:ok, fetch} = Fetches.start(ctx.scope, ctx.library.uuid, url)
    probe!(fetch)
  end

  defp run!(fetch) do
    assert :ok = FetchJob.perform(%Oban.Job{args: %{"fetch" => fetch.uuid}})
    TestRepo.get!(Fetch, fetch.uuid)
  end

  defp wait_for_mailbox(pid, count, tries \\ 500) do
    {:message_queue_len, len} = Process.info(pid, :message_queue_len)

    cond do
      len >= count -> :ok
      tries == 0 -> flunk("#{len} of #{count} messages reached the job")
      true -> Process.sleep(10) && wait_for_mailbox(pid, count, tries - 1)
    end
  end

  defp library_files(library) do
    TestRepo.all(
      from(f in StorageFile,
        where: f.library_uuid == ^library.uuid,
        order_by: f.original_file_name
      )
    )
  end

  describe "start/4" do
    test "makes the row and queues the look", ctx do
      Fetches.subscribe(ctx.scope)

      assert {:ok, fetch} =
               Fetches.start(
                 ctx.scope,
                 ctx.library.uuid,
                 "have a look: https://site.example/album/1"
               )

      assert fetch.status == "probing"
      assert fetch.url == "https://site.example/album/1"
      assert fetch.site == "site.example"

      assert [%{queue: "photo_fetches"}] =
               Oban.Testing.all_enqueued(repo: TestRepo, worker: PhoenixKitPhotos.StagingSweepJob)

      assert_receive {:phoenix_kit_photos_fetch, %Fetch{uuid: uuid}} when uuid == fetch.uuid

      assert TestRepo.exists?(
               from(j in Oban.Job,
                 where:
                   j.worker == "PhoenixKitPhotos.Fetches.ProbeJob" and
                     fragment("?->>'fetch' = ?", j.args, ^fetch.uuid)
               )
             )
    end

    test "refuses what is not a link, a library the person may not add to, an unconfirmed email",
         ctx do
      assert {:error, :not_a_link} = Fetches.start(ctx.scope, ctx.library.uuid, "no link here")

      stranger = confirmed_user_fixture("stranger-#{ctx.n}@example.com")

      assert {:error, :not_allowed} =
               Fetches.start(scope_for(stranger), ctx.library.uuid, "https://a.example/1")

      fresh = user_fixture("unconfirmed-#{ctx.n}@example.com")
      own = library_fixture(fresh)

      assert {:error, :email_unconfirmed} =
               Fetches.start(scope_for(fresh), own.uuid, "https://a.example/1")
    end

    test "does nothing while fetching is off, or without a proxy", ctx do
      config = Application.get_env(:phoenix_kit_photos, Fetches)

      Application.put_env(:phoenix_kit_photos, Fetches, Keyword.put(config, :enabled, false))

      assert {:error, :unavailable} =
               Fetches.start(ctx.scope, ctx.library.uuid, "https://a.example/1")

      Application.put_env(:phoenix_kit_photos, Fetches, Keyword.put(config, :proxy, ""))

      assert {:error, :unavailable} =
               Fetches.start(ctx.scope, ctx.library.uuid, "https://a.example/1")

      refute Fetches.available?()
    end
  end

  describe "the look (ProbeJob)" do
    test "an album through gallery-dl, every request through the proxy", ctx do
      fetch = started!(ctx)

      assert fetch.status == "ready"
      assert fetch.tool == "gallery_dl"
      assert fetch.info["kind"] == "collection"

      assert [
               %{"index" => 1, "key" => "a", "title" => "First photo", "author" => "Ann Author"},
               %{"key" => "b"},
               %{"key" => "c"}
             ] =
               fetch.info["entries"]

      assert [args] = calls(ctx)
      assert ["--proxy", "http://127.0.0.1:4750" | _] = args
      refute File.exists?(Path.join([ctx.work, fetch.uuid, "probe"]))
      assert_receive {:looked, uuid, "ready"} when uuid == fetch.uuid
    end

    test "a video: gallery-dl does not know the site, yt-dlp does", ctx do
      mode("video")
      fetch = started!(ctx, "https://video.example/watch/1")

      assert fetch.status == "ready"
      assert fetch.tool == "yt_dlp"
      assert fetch.info["kind"] == "single"
      assert fetch.info["sizes"] == %{"default" => 650_000, "best" => 2_450_000}
      assert fetch.info["heights"] == %{"default" => 1080, "best" => 2160}
      assert [gdl, ytdlp] = calls(ctx)
      assert "--config-ignore" in gdl
      assert "--ignore-config" in ytdlp
    end

    test "what cannot be fetched says why", ctx do
      for {mode, code} <- [
            {"login", "needs_login"},
            {"blocked", "blocked"},
            {"unsupported", "unsupported"},
            {"video_long", "too_long"}
          ] do
        mode(mode)
        fetch = started!(ctx, "https://#{mode}.example/1")

        assert {fetch.status, fetch.error_code} == {"unavailable", code},
               "#{mode}: #{inspect({fetch.status, fetch.error_code})}"

        assert is_binary(Fetches.error_message(fetch))
        assert_receive {:looked, _, "unavailable"}
      end
    end

    test "gallery-dl's own error, which -J puts in its JSON, says why; yt-dlp is not asked",
         ctx do
      for {mode, code, detail} <- [
            {"tweet_unavailable", "needs_login", "AbortExtraction: 'Unavailable'"},
            {"json_login", "needs_login", "AuthRequired: Account credentials required"},
            {"json_not_found", "not_found", "NotFoundError: Requested tweet could not be found"}
          ] do
        File.rm(ctx.log)
        mode(mode)
        fetch = started!(ctx, "https://x.example/ann/status/#{ctx.n}")

        assert {fetch.status, fetch.error_code, fetch.error} == {"unavailable", code, detail},
               "#{mode}: #{inspect({fetch.status, fetch.error_code, fetch.error})}"

        # Not yt-dlp's "No video could be found in this tweet" for a photo post.
        assert [_gallery_dl] = calls(ctx)
        assert_receive {:looked, _, "unavailable"}
      end
    end

    test "a tweet still unavailable with the person's login is not there for them", ctx do
      cookies = ".site.example\tTRUE\t/\tTRUE\t0\tsessionid\ts3cret\n"
      assert {:ok, _} = SiteLogins.put(ctx.scope, "https://site.example/", cookies)
      mode("tweet_unavailable")
      fetch = started!(ctx, "https://site.example/ann/status/1")
      assert {fetch.status, fetch.error_code} == {"unavailable", "not_found"}
    end
  end

  describe "confirm/3" do
    test "refused without the rights confirmation, and before the look is done", ctx do
      {:ok, probing} = Fetches.start(ctx.scope, ctx.library.uuid, "https://site.example/album/1")
      assert {:error, :not_ready} = Fetches.confirm(ctx.scope, probing.uuid, %{"rights" => true})

      fetch = probe!(probing)
      assert {:error, :rights} = Fetches.confirm(ctx.scope, fetch.uuid, %{})
      assert {:error, :rights} = Fetches.confirm(ctx.scope, fetch.uuid, %{"rights" => "false"})

      assert {:error, :no_items} =
               Fetches.confirm(ctx.scope, fetch.uuid, %{"rights" => true, "items" => ["9"]})

      stranger = confirmed_user_fixture("other-#{ctx.n}@example.com")

      assert {:error, :not_found} =
               Fetches.confirm(scope_for(stranger), fetch.uuid, %{"rights" => true})
    end

    test "records the confirmation and the choices, and queues the fetch", ctx do
      fetch = started!(ctx)

      assert {:ok, queued} =
               Fetches.confirm(ctx.scope, fetch.uuid, %{
                 "rights" => "true",
                 "items" => ["1", "3"],
                 "quality" => "best"
               })

      assert queued.status == "queued"
      assert queued.choices == %{"items" => [1, 3], "quality" => "best"}
      assert queued.rights_wording == Fetches.rights_wording()
      assert %NaiveDateTime{} = queued.rights_confirmed_at

      assert TestRepo.exists?(
               from(j in Oban.Job,
                 where:
                   j.worker == "PhoenixKitPhotos.Fetches.FetchJob" and
                     fragment("?->>'fetch' = ?", j.args, ^fetch.uuid)
               )
             )
    end
  end

  describe "the person's own date" do
    test "confirm/3 keeps it only when asked for, and refuses one that is not plausible", ctx do
      fetch = started!(ctx)
      base = %{"rights" => true}

      assert {:error, :bad_date} =
               Fetches.confirm(
                 ctx.scope,
                 fetch.uuid,
                 Map.merge(base, %{"redate" => true, "date" => "soon"})
               )

      assert {:error, :implausible_date} =
               Fetches.confirm(
                 ctx.scope,
                 fetch.uuid,
                 Map.merge(base, %{"redate" => "true", "date" => "1800-01-01"})
               )

      future = Date.utc_today() |> Date.add(10) |> Date.to_iso8601()

      assert {:error, :implausible_date} =
               Fetches.confirm(
                 ctx.scope,
                 fetch.uuid,
                 Map.merge(base, %{"redate" => true, "date" => future})
               )

      assert {:ok, queued} =
               Fetches.confirm(
                 ctx.scope,
                 fetch.uuid,
                 Map.merge(base, %{"redate" => true, "date" => "2002-06-01", "time" => "18:30"})
               )

      assert queued.choices["date"] == "2002-06-01T18:30:00"

      other = started!(ctx, "https://site.example/album/2")

      assert {:ok, plain} =
               Fetches.confirm(
                 ctx.scope,
                 other.uuid,
                 Map.merge(base, %{"redate" => false, "date" => "2002-06-01"})
               )

      refute Map.has_key?(plain.choices, "date")
    end

    test "a video posted last week, filmed in 2002, is dated 2002 by hand", ctx do
      mode("video")
      fetch = started!(ctx, "https://video.example/watch/1")

      {:ok, _} =
        Fetches.confirm(ctx.scope, fetch.uuid, %{
          "rights" => true,
          "redate" => true,
          "date" => "2002-06-01"
        })

      assert %{status: "done"} = run!(fetch)
      assert [file] = library_files(ctx.library)
      # Named by the post, as before; dated by the person, which nothing automatic undoes.
      assert file.original_file_name == "A fake video 2005-04-24 03.31.52.mp4"
      assert file.taken_at_source == "manual"
      assert file.taken_on == ~D[2002-06-01]
    end

    test "a collection: the earliest file gets the date, and every file is dated by hand", ctx do
      fetch = started!(ctx)

      {:ok, _} =
        Fetches.confirm(ctx.scope, fetch.uuid, %{
          "rights" => true,
          "redate" => true,
          "date" => "1999-12-31"
        })

      assert %{status: "done"} = run!(fetch)
      files = library_files(ctx.library)
      assert length(files) == 3
      assert Enum.all?(files, &(&1.taken_at_source == "manual"))

      earliest =
        files
        |> Enum.map(&ManualDate.local/1)
        |> Enum.min(NaiveDateTime)

      assert NaiveDateTime.to_date(earliest) == ~D[1999-12-31]
    end
  end

  describe "kept together as a stack" do
    alias PhoenixKit.Modules.Storage.Stacks

    defp stack_pages(stack_uuid) do
      for file <- Stacks.files(stack_uuid), do: Fetches.source_for(file.uuid).url
    end

    test "suggested for one post with several files, offered for any collection", ctx do
      album = started!(ctx)
      assert Fetches.stack_offered?(album)
      refute Fetches.stack_offered?(album, 1)
      refute Fetches.stack_suggested?(album)

      mode("post")
      assert Fetches.stack_suggested?(started!(ctx, "https://site.example/post/1"))

      mode("video")
      video = started!(ctx, "https://video.example/watch/1")
      refute Fetches.stack_offered?(video)
      refute Fetches.stack_suggested?(video)
    end

    test "confirm/3 keeps the choice only when asked for and a stack can be made", ctx do
      fetch = started!(ctx)
      {:ok, plain} = Fetches.confirm(ctx.scope, fetch.uuid, %{"rights" => true})
      refute Map.has_key?(plain.choices, "stack")

      one = started!(ctx)

      {:ok, one} =
        Fetches.confirm(ctx.scope, one.uuid, %{
          "rights" => true,
          "stack" => "true",
          "items" => [2]
        })

      refute Map.has_key?(one.choices, "stack")

      titled = started!(ctx)

      {:ok, titled} =
        Fetches.confirm(ctx.scope, titled.uuid, %{
          "rights" => true,
          "stack" => "true",
          "stack_title" => "  The letter "
        })

      assert titled.choices["stack"] == %{"title" => "The letter"}

      untitled = started!(ctx)

      {:ok, untitled} =
        Fetches.confirm(ctx.scope, untitled.uuid, %{"rights" => true, "stack" => true})

      assert untitled.choices["stack"] == %{"title" => nil}
    end

    test "the post's files become one stack, in the post's order, the first its cover", ctx do
      mode("post")
      fetch = started!(ctx, "https://site.example/post/1")

      {:ok, _} =
        Fetches.confirm(ctx.scope, fetch.uuid, %{
          "rights" => true,
          "stack" => true,
          "stack_title" => "A letter"
        })

      assert %{status: "done", progress: %{"saved" => 3}} = run!(fetch)

      assert [stack_uuid] = library_files(ctx.library) |> Enum.map(& &1.stack_uuid) |> Enum.uniq()
      assert Stacks.get(stack_uuid).title == "A letter"

      assert stack_pages(stack_uuid) == [
               "https://site.example/p/p1",
               "https://site.example/p/p2",
               "https://site.example/p/p3"
             ]
    end

    test "without the choice nothing is stacked", ctx do
      mode("post")
      fetch = started!(ctx, "https://site.example/post/1")
      {:ok, _} = Fetches.confirm(ctx.scope, fetch.uuid, %{"rights" => true})
      assert %{status: "done"} = run!(fetch)
      assert Enum.all?(library_files(ctx.library), &is_nil(&1.stack_uuid))
    end

    test "a run again adds what it brings to the stack of the run before", ctx do
      mode("post")
      fetch = started!(ctx, "https://site.example/post/1")

      {:ok, _} =
        Fetches.confirm(ctx.scope, fetch.uuid, %{
          "rights" => true,
          "stack" => true,
          "items" => [1, 2]
        })

      done = run!(fetch)
      assert [stack_uuid] = library_files(ctx.library) |> Enum.map(& &1.stack_uuid) |> Enum.uniq()

      # As if the third had been chosen too and failed.
      TestRepo.update_all(from(f in Fetch, where: f.uuid == ^done.uuid),
        set: [status: "failed", choices: Map.put(done.choices, "items", [1, 2, 3])]
      )

      assert {:ok, queued} = Fetches.retry(ctx.scope, done.uuid)
      assert queued.choices["items"] == [3]
      assert %{status: "done"} = run!(queued)

      files = library_files(ctx.library)
      assert length(files) == 3
      assert Enum.all?(files, &(&1.stack_uuid == stack_uuid))
    end

    test "a file already here joins; one in a stack of the person's own stays there", ctx do
      mode("post")
      first = started!(ctx, "https://site.example/post/1")
      {:ok, _} = Fetches.confirm(ctx.scope, first.uuid, %{"rights" => true, "items" => [1]})
      run!(first)

      again = started!(ctx, "https://site.example/post/1")
      {:ok, _} = Fetches.confirm(ctx.scope, again.uuid, %{"rights" => true, "stack" => true})
      assert %{progress: %{"saved" => 2, "duplicates" => 1}} = run!(again)

      assert [stack_uuid] = library_files(ctx.library) |> Enum.map(& &1.stack_uuid) |> Enum.uniq()
      assert length(stack_pages(stack_uuid)) == 3

      # Everything is in that stack now: fetching it once more changes nothing.
      once_more = started!(ctx, "https://site.example/post/1")
      {:ok, _} = Fetches.confirm(ctx.scope, once_more.uuid, %{"rights" => true, "stack" => true})
      assert %{progress: %{"duplicates" => 3}} = run!(once_more)
      assert :none = Fetches.stack(TestRepo.get!(Fetch, once_more.uuid), ctx.scope)

      assert [^stack_uuid] =
               library_files(ctx.library) |> Enum.map(& &1.stack_uuid) |> Enum.uniq()
    end
  end

  describe "the file a card opens (first_files/1)" do
    test "the first file in the library, also when it was already there; not a trashed one",
         ctx do
      fetch = started!(ctx)
      {:ok, _} = Fetches.confirm(ctx.scope, fetch.uuid, %{"rights" => true, "items" => [1, 3]})
      done = run!(fetch)

      [first | _] = Fetches.items(done)
      assert %{uuid: uuid, short_code: code} = Fetches.first_file(done)
      assert uuid == first.file_uuid
      assert is_binary(code)

      again = started!(ctx)
      {:ok, _} = Fetches.confirm(ctx.scope, again.uuid, %{"rights" => true, "items" => [1]})
      again = run!(again)
      assert %{progress: %{"duplicates" => 1}} = again
      assert %{uuid: ^uuid} = Fetches.first_files([done, again])[again.uuid]

      TestRepo.update_all(from(f in StorageFile, where: f.uuid == ^uuid),
        set: [trashed_at: DateTime.utc_now() |> DateTime.truncate(:second)]
      )

      assert %{uuid: next} = Fetches.first_file(done)
      refute next == uuid
      assert Fetches.first_file(again) == nil
      assert Fetches.first_files([]) == %{}
    end
  end

  describe "the fetch (FetchJob)" do
    test "stores the chosen photos, with their titles, sources and dates", ctx do
      fetch = started!(ctx)
      {:ok, _} = Fetches.confirm(ctx.scope, fetch.uuid, %{"rights" => true, "items" => [1, 3]})
      done = run!(fetch)

      assert done.status == "done"
      assert %{"saved" => 2, "failed" => 0, "duplicates" => 0} = done.progress
      assert [_, fetch_args] = calls(ctx)

      assert ["--filter", ~s(filename in {"a", "c"})] ==
               Enum.slice(fetch_args, Enum.find_index(fetch_args, &(&1 == "--filter")), 2)

      files = library_files(ctx.library)

      assert Enum.sort(Enum.map(files, & &1.original_file_name)) == [
               "First photo 2019-05-01 10.20.30.png",
               "c.png"
             ]

      first = Enum.find(files, &(&1.original_file_name =~ "First"))

      assert FileDetails.translated_title(TestRepo.get!(StorageFile, first.uuid)) == "First photo"

      assert %{
               url: "https://site.example/p/a",
               site: "site.example",
               author: "Ann Author",
               title: "First photo"
             } =
               Fetches.source_for(first.uuid)

      assert [%Item{position: 1, status: "stored"}, %Item{position: 3, status: "stored"}] =
               Fetches.items(done)

      # Core's viewer lists where it came from (`config :phoenix_kit, :media_file_info`).
      assert [
               %{
                 label: "Source:",
                 text: "site.example · by Ann Author",
                 href: "https://site.example/p/a"
               },
               %{label: "Posted:", text: "1 May 2019"}
             ] = Fetches.file_info(first)

      assert [] == Fetches.file_info(%{uuid: Ecto.UUID.generate()})
      assert_receive {:finished, uuid, "done"} when uuid == done.uuid
      refute File.exists?(Path.join(ctx.work, done.uuid))
    end

    test "the size cap stops a tool even while it prints no progress", ctx do
      fetch = started!(ctx)
      {:ok, _} = Fetches.confirm(ctx.scope, fetch.uuid, %{"rights" => true})
      config = Application.get_env(:phoenix_kit_photos, Fetches)

      Application.put_env(
        :phoenix_kit_photos,
        Fetches,
        Keyword.put(config, :max_file_bytes, 1024)
      )

      mode("silent_too_big")

      task = Task.async(fn -> run!(fetch) end)
      result = Task.yield(task, 5_000) || Task.shutdown(task, :brutal_kill)
      assert {:ok, %{status: "failed", error_code: "too_big"}} = result
      assert library_files(ctx.library) == []
    end

    test "a video is joined, stored and named by when it was posted", ctx do
      mode("video")
      fetch = started!(ctx, "https://video.example/watch/1")
      {:ok, _} = Fetches.confirm(ctx.scope, fetch.uuid, %{"rights" => true})
      done = run!(fetch)

      assert done.status == "done"
      assert [file] = library_files(ctx.library)
      assert file.original_file_name == "A fake video 2005-04-24 03.31.52.mp4"
      assert file.file_type == "video"

      assert %{author: "Vic Uploader", url: "https://video.example/watch/1"} =
               Fetches.source_for(file.uuid)
    end

    test "the same files again are counted as already there", ctx do
      fetch = started!(ctx)
      {:ok, _} = Fetches.confirm(ctx.scope, fetch.uuid, %{"rights" => true})
      assert %{status: "done", progress: %{"saved" => 3}} = run!(fetch)

      again = started!(ctx)
      assert again.info["previous"]
      {:ok, _} = Fetches.confirm(ctx.scope, again.uuid, %{"rights" => true})
      assert %{status: "done", progress: %{"saved" => 0, "duplicates" => 3}} = run!(again)
      assert length(library_files(ctx.library)) == 3
    end

    test "nothing brought in: the reason from the tool", ctx do
      mode("video_too_big")
      fetch = started!(ctx, "https://video.example/watch/1")
      {:ok, _} = Fetches.confirm(ctx.scope, fetch.uuid, %{"rights" => true})
      assert %{status: "failed", error_code: "too_big"} = run!(fetch)
    end

    test "waits its turn while another of the person's fetches runs", ctx do
      fetch = started!(ctx)
      {:ok, _} = Fetches.confirm(ctx.scope, fetch.uuid, %{"rights" => true})

      other = started!(ctx, "https://site.example/album/2")

      TestRepo.update_all(from(f in Fetch, where: f.uuid == ^other.uuid),
        set: [status: "running", updated_at: NaiveDateTime.utc_now()]
      )

      assert {:snooze, 15} = FetchJob.perform(%Oban.Job{args: %{"fetch" => fetch.uuid}})
      assert Fetches.waiting_before(TestRepo.get!(Fetch, fetch.uuid)) == 1

      # A running row long silent lost its job: it no longer holds the turn.
      TestRepo.update_all(from(f in Fetch, where: f.uuid == ^other.uuid),
        set: [updated_at: ~N[2020-01-01 00:00:00]]
      )

      assert %{status: "done"} = run!(fetch)
    end

    test "a stalled tool is ended", ctx do
      config = Application.get_env(:phoenix_kit_photos, Fetches)
      Application.put_env(:phoenix_kit_photos, Fetches, Keyword.put(config, :stall_s, 1))
      mode("video_stall")
      fetch = started!(ctx, "https://video.example/watch/1")
      {:ok, _} = Fetches.confirm(ctx.scope, fetch.uuid, %{"rights" => true})
      assert %{status: "failed", error_code: "stalled"} = run!(fetch)
    end
  end

  describe "cancel/2" do
    test "a fetch never confirmed is forgotten", ctx do
      fetch = started!(ctx)
      Fetches.subscribe(ctx.scope)
      assert {:ok, :removed} = Fetches.cancel(ctx.scope, fetch.uuid)
      refute TestRepo.get(Fetch, fetch.uuid)
      assert_receive {:phoenix_kit_photos_fetch_removed, uuid} when uuid == fetch.uuid
    end

    test "a queued fetch is cancelled with its job", ctx do
      fetch = started!(ctx)
      {:ok, _} = Fetches.confirm(ctx.scope, fetch.uuid, %{"rights" => true})
      assert {:ok, %{status: "cancelled"}} = Fetches.cancel(ctx.scope, fetch.uuid)

      assert TestRepo.one(
               from(j in Oban.Job,
                 where:
                   j.worker == "PhoenixKitPhotos.Fetches.FetchJob" and
                     fragment("?->>'fetch' = ?", j.args, ^fetch.uuid),
                 select: j.state
               )
             ) == "cancelled"

      assert :ok = FetchJob.perform(%Oban.Job{args: %{"fetch" => fetch.uuid}})
      assert %{status: "cancelled"} = TestRepo.get!(Fetch, fetch.uuid)
    end

    test "a running fetch stops, and the tool's children go with it", ctx do
      mode("video_slow")
      fetch = started!(ctx, "https://video.example/watch/1")
      {:ok, _} = Fetches.confirm(ctx.scope, fetch.uuid, %{"rights" => true})
      Fetches.subscribe(ctx.scope)

      task = Task.async(fn -> FetchJob.perform(%Oban.Job{args: %{"fetch" => fetch.uuid}}) end)

      assert_receive {:phoenix_kit_photos_fetch,
                      %Fetch{status: "running", progress: %{"bytes" => b}}}
                     when is_integer(b) and b > 0,
                     10_000

      child =
        Path.join([ctx.work, fetch.uuid, "files", "child.pid"]) |> File.read!() |> String.trim()

      assert {:ok, %{status: "cancelled"}} = Fetches.cancel(ctx.scope, fetch.uuid)
      assert :ok = Task.await(task, 15_000)

      assert %{status: "cancelled"} = TestRepo.get!(Fetch, fetch.uuid)
      stat = File.read("/proc/#{child}/stat")
      assert match?({:error, _}, stat) or elem(stat, 1) =~ ~r/\) Z/
    end

    test "a file the tool reported as the cancel came in is still stored", ctx do
      mode("wait_go")
      fetch = started!(ctx)
      {:ok, _} = Fetches.confirm(ctx.scope, fetch.uuid, %{"rights" => true})
      Fetches.subscribe(ctx.scope)

      task = Task.async(fn -> FetchJob.perform(%Oban.Job{args: %{"fetch" => fetch.uuid}}) end)

      assert_receive {:phoenix_kit_photos_fetch, %Fetch{progress: %{"saved" => 1}}}, 10_000

      # Held, so the cancel and the second file's lines queue up in that order.
      :erlang.suspend_process(task.pid)
      assert {:ok, %{status: "cancelled"}} = Fetches.cancel(ctx.scope, fetch.uuid)
      File.write!(Path.join([ctx.work, fetch.uuid, "go"]), "")
      wait_for_mailbox(task.pid, 4)
      :erlang.resume_process(task.pid)

      assert :ok = Task.await(task, 15_000)
      assert %{status: "cancelled", progress: %{"saved" => 2}} = TestRepo.get!(Fetch, fetch.uuid)
      assert length(library_files(ctx.library)) == 2
    end

    test "cancelling during the look: the look ends with no row to write, and no crash", ctx do
      assert {:ok, fetch} = Fetches.start(ctx.scope, ctx.library.uuid, "https://site.example/a/1")
      assert {:ok, :removed} = Fetches.cancel(ctx.scope, fetch.uuid)

      # The job that was already looking finishes its look now.
      assert :ok = ProbeJob.probe(fetch)
      refute TestRepo.get(Fetch, fetch.uuid)
    end

    test "a job's copy read before the cancel does not undo it", ctx do
      fetch = started!(ctx)
      {:ok, queued} = Fetches.confirm(ctx.scope, fetch.uuid, %{"rights" => true})
      assert {:ok, %{status: "cancelled"}} = Fetches.cancel(ctx.scope, fetch.uuid)

      # What `FetchJob.start_running` writes, from the copy it read before.
      assert {:error, :moved_on} =
               Fetches.transition(queued, ["queued", "running"], %{status: "running"})

      assert %{status: "cancelled"} = TestRepo.get!(Fetch, fetch.uuid)
    end

    test "a fetch its job already ended is not cancelled over", ctx do
      fetch = started!(ctx)
      {:ok, _} = Fetches.confirm(ctx.scope, fetch.uuid, %{"rights" => true})
      done = run!(fetch)
      assert done.status == "done"
      assert {:error, :ended} = Fetches.cancel(ctx.scope, fetch.uuid)
      assert %{status: "done"} = TestRepo.get!(Fetch, fetch.uuid)
    end
  end

  describe "retry/2" do
    test "fetches only what is not in yet", ctx do
      fetch = started!(ctx)
      {:ok, _} = Fetches.confirm(ctx.scope, fetch.uuid, %{"rights" => true})
      done = run!(fetch)
      assert {:error, :nothing_missing} = Fetches.retry(ctx.scope, done.uuid)

      TestRepo.delete_all(from(i in Item, where: i.fetch_uuid == ^done.uuid and i.position == 2))
      TestRepo.update_all(from(f in Fetch, where: f.uuid == ^done.uuid), set: [status: "failed"])

      assert {:ok, queued} = Fetches.retry(ctx.scope, done.uuid)
      assert queued.status == "queued"
      assert queued.choices["items"] == [2]
    end

    test "refused while the last run is still stopping, and the row is left as it was", ctx do
      fetch = started!(ctx)
      {:ok, _} = Fetches.confirm(ctx.scope, fetch.uuid, %{"rights" => true})
      assert {:ok, %{status: "cancelled"}} = Fetches.cancel(ctx.scope, fetch.uuid)

      # The cancelled run is still storing the file in hand: its job is executing.
      TestRepo.update_all(
        from(j in Oban.Job,
          where:
            j.worker == "PhoenixKitPhotos.Fetches.FetchJob" and
              fragment("?->>'fetch' = ?", j.args, ^fetch.uuid)
        ),
        set: [state: "executing"]
      )

      assert {:error, :stopping} = Fetches.retry(ctx.scope, fetch.uuid)
      assert %{status: "cancelled"} = TestRepo.get!(Fetch, fetch.uuid)

      # Once it has stopped, Retry queues a job of its own.
      TestRepo.update_all(
        from(j in Oban.Job, where: fragment("?->>'fetch' = ?", j.args, ^fetch.uuid)),
        set: [state: "completed"]
      )

      assert {:ok, %{status: "queued"}} = Fetches.retry(ctx.scope, fetch.uuid)
    end

    test "a look that failed is looked at again", ctx do
      mode("blocked")
      fetch = started!(ctx)
      assert fetch.status == "unavailable"
      mode("album")
      assert {:ok, %{status: "probing"}} = Fetches.retry(ctx.scope, fetch.uuid)
      assert %{status: "ready"} = probe!(fetch)
    end
  end

  describe "the person's lists" do
    test "cards of a library, dismissing, and nobody else's", ctx do
      fetch = started!(ctx)
      {:ok, _} = Fetches.confirm(ctx.scope, fetch.uuid, %{"rights" => true})
      done = run!(fetch)

      assert [%{uuid: uuid}] = Fetches.for_library(ctx.scope, ctx.library.uuid)
      assert uuid == done.uuid
      assert [_] = Fetches.list(ctx.scope)

      stranger = confirmed_user_fixture("nosy-#{ctx.n}@example.com")
      assert [] == Fetches.for_library(scope_for(stranger), ctx.library.uuid)
      assert {:error, :not_found} = Fetches.dismiss(scope_for(stranger), done.uuid)

      assert {:ok, _} = Fetches.dismiss(ctx.scope, done.uuid)
      assert [] == Fetches.for_library(ctx.scope, ctx.library.uuid)
      assert [] == Fetches.list(ctx.scope)
    end

    test "the rights box is remembered once confirmed, and asked again for a new wording", ctx do
      refute Fetches.rights_remembered?(ctx.owner.uuid)
      fetch = started!(ctx)
      {:ok, _} = Fetches.confirm(ctx.scope, fetch.uuid, %{"rights" => true})
      assert Fetches.rights_remembered?(ctx.owner.uuid)

      TestRepo.update_all(from(f in Fetch, where: f.uuid == ^fetch.uuid),
        set: [rights_wording: "2000-01-01"]
      )

      refute Fetches.rights_remembered?(ctx.owner.uuid)
      refute Fetches.rights_remembered?(nil)
    end

    test "a fetch that ended well leaves the cards after a few seconds; a failed one stays",
         ctx do
      fetch = started!(ctx)
      {:ok, _} = Fetches.confirm(ctx.scope, fetch.uuid, %{"rights" => true})
      done = run!(fetch)
      assert Fetches.on_cards?(done)
      assert Fetches.card_left_ms(done) in 1..10_000

      ago = NaiveDateTime.add(Fetches.now(), -11)
      gone = %{done | finished_at: ago}
      refute Fetches.on_cards?(gone)
      assert Fetches.card_left_ms(gone) <= 0

      some_failed = %{gone | progress: Map.put(done.progress || %{}, "failed", 1)}
      assert Fetches.on_cards?(some_failed)
      assert Fetches.on_cards?(%{gone | status: "failed"})
      assert Fetches.on_cards?(%{gone | status: "cancelled"})
      assert Fetches.card_left_ms(%{done | status: "running", finished_at: nil}) == nil

      TestRepo.update_all(from(f in Fetch, where: f.uuid == ^done.uuid), set: [finished_at: ago])
      assert [] == Fetches.for_library(ctx.scope, ctx.library.uuid)
      assert [_] = Fetches.list(ctx.scope)
    end
  end

  describe "site logins" do
    @cookies ".site.example\tTRUE\t/\tTRUE\t0\tsessionid\ts3cret\n.bank.example\tTRUE\t/\tTRUE\t0\tsession\tnope\n"

    test "kept to the site, encrypted, never listed, written only for the fetch", ctx do
      assert {:ok, login} = SiteLogins.put(ctx.scope, "https://www.site.example/x", @cookies)
      assert login.site == "site.example"
      assert login.cookie_count == 1
      assert login.cookies == nil

      stored =
        TestRepo.one!(from(l in SiteLogin, where: l.uuid == ^login.uuid, select: l.cookies))

      refute stored =~ "s3cret"
      assert [%{site: "site.example", cookies: nil}] = SiteLogins.list(ctx.scope)

      fetch = started!(ctx)
      assert fetch.status == "ready"
      assert [args] = calls(ctx)
      cookies_at = Enum.at(args, Enum.find_index(args, &(&1 == "--cookies")) + 1)
      refute File.exists?(cookies_at), "the cookie file outlives the look"
      assert TestRepo.one!(from(l in SiteLogin, where: l.uuid == ^login.uuid)).last_worked_at

      dir = Path.join(ctx.work, "c")
      path = SiteLogins.cookie_file(to_string(ctx.owner.uuid), "https://site.example/a", dir)
      assert File.read!(path) =~ "sessionid\ts3cret"
      refute File.read!(path) =~ "nope"
      assert {:ok, %{mode: mode}} = File.stat(path)
      assert Bitwise.band(mode, 0o077) == 0

      assert {:error, :empty} = SiteLogins.put(ctx.scope, "x.com", @cookies)
      assert :ok = SiteLogins.delete(ctx.scope, "site.example")
      assert [] == SiteLogins.list(ctx.scope)
    end

    test "a cookies.txt exported on a site's other name is a login for the site", ctx do
      cookies =
        ".twitter.com\tTRUE\t/\tTRUE\t0\tauth_token\tt0ken\n" <>
          ".x.com\tTRUE\t/\tTRUE\t0\tct0\tcsrf\n.bank.example\tTRUE\t/\tTRUE\t0\ts\tnope\n"

      assert {:ok, login} = SiteLogins.put(ctx.scope, "https://twitter.com/someone", cookies)
      assert login.site == "x.com"
      assert login.cookie_count == 2

      dir = Path.join(ctx.work, "tw")
      path = SiteLogins.cookie_file(to_string(ctx.owner.uuid), "https://twitter.com/a/1", dir)
      assert File.read!(path) =~ "auth_token\tt0ken"
      refute File.read!(path) =~ "nope"
    end
  end

  describe "housekeeping and notifications" do
    test "sweep forgets old unconfirmed looks and ends fetches whose job died", ctx do
      old = started!(ctx)

      TestRepo.update_all(from(f in Fetch, where: f.uuid == ^old.uuid),
        set: [updated_at: ~N[2020-01-01 00:00:00]]
      )

      dead = started!(ctx, "https://site.example/album/2")

      TestRepo.update_all(from(f in Fetch, where: f.uuid == ^dead.uuid),
        set: [status: "running", updated_at: ~N[2020-01-01 00:00:00]]
      )

      assert :ok = Fetches.sweep()
      refute TestRepo.get(Fetch, old.uuid)
      assert %{status: "failed", error_code: "stalled"} = TestRepo.get!(Fetch, dead.uuid)
    end

    test "a long fetch rings the bell; every ended fetch reaches the host", ctx do
      fetch = started!(ctx)
      now = NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second)

      long = %{
        fetch
        | status: "done",
          started_at: NaiveDateTime.add(now, -120),
          finished_at: now,
          progress: %{"saved" => 2}
      }

      assert Notify.long?(long)
      assert :ok = Notify.finished(long)
      assert_receive {:finished, _, "done"}

      assert %{metadata: %{"notification_text" => text, "notification_link" => link}} =
               TestRepo.one!(
                 from(e in Entry,
                   where: e.action == "photos.fetch_done" and e.resource_uuid == ^fetch.uuid
                 )
               )

      assert text =~ "site.example"
      assert link == "/library/#{ctx.library.uuid}"

      short = %{long | started_at: NaiveDateTime.add(now, -5)}
      refute Notify.long?(short)
    end
  end
end
