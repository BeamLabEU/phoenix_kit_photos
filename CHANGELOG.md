# Changelog

## 0.7.0 - 2027-01-01

Needs PhoenixKit core 3.15 (localized month names, `ModuleChain`): the requirement is now
`>= 3.15.0 and < 4.0.0`. Reload core's vendored JavaScript with the update: the timeline's bulk
dialog opens through core's `PkDialog` hook. No new migration.

### Added

- **Saved site logins survive a key rotation.** `PhoenixKitPhotos.encrypted_columns/0` names the
  column that holds them, so core re-encrypts it when the integration key is rotated; without it
  the logins would be unreadable afterwards.

### Changed

- **The timeline's bulk dialog (move, date, place, links, trash) is core's modal.** It closes with
  Escape as well as with Cancel or a click outside. Once something has been typed, the first
  Escape or click outside is refused and a second one closes it, so a stray key does not lose the
  input; Cancel closes at once.
- **Month and weekday names come from core's catalogue**, so they are translated in every language
  core has them in, not only Estonian and Russian. Those two read as before.
- File sizes in the info panel use core's units: `12.3 KB` instead of `12 KB`, and gigabytes above
  one (`2.1 GB` instead of `2150.4 MB`).
- Selects use core's `<.select>` or the wrapper daisyUI 5 expects.
- JSON goes through Elixir's built-in `JSON` module instead of Jason.

### Fixed

- **A failed read of the installed migration version is no longer taken for "not installed".**
  `mix phoenix_kit.update` answered that with a migration whose rollback drops this package's
  tables. The version is read through core's `PhoenixKit.Migrations.ModuleChain`, which raises
  when the database cannot be read. The stored marker is unchanged.
- README: the installation snippet names the current versions of this package and of core.

## 0.6.0 - 2026-12-06

Needs PhoenixKit core 3.11 (`Stacks.reorder/3`): the requirement is now `~> 3.11`.

### Added

- **A fetch can keep what it brings together as one stack.** The fetch dialog has *Keep them
  together as a stack*, with an optional title, for a link with several files. It starts ticked
  when the link is one post (every file has the same posting time: a tweet with five photos of
  a letter) and unticked for an album or a profile (`Fetches.stack_suggested?/1`,
  `stack_offered?/2`). When the files are in, `FetchJob` makes the stack in the post's order,
  the first as its cover (`Fetches.stack/2`). Retry adds what it brings to the stack of the run
  before. A file that was already in the library joins the stack unless it is already in a stack
  the person made.
- **A stack's tile shows its title over the picture**, in up to four lines on a tall tile, two or
  one on a short one, and none on a tile too small for it. On a video tile it sits above the
  duration and uses the tile's full width. Prints and film place it beside their own badges.

- **Edit stack puts the stack's photos in order.** The dialog shows every page as a numbered
  picture; drag one to its place (a mouse at once, a finger after holding it a moment, so a swipe
  still scrolls), or move the focused one with the arrow keys, Home and End. Save sends the order
  with the title and date (`order` field, `PhotoStackOrder` hook, core's `Stacks.reorder/3`); the
  first becomes the cover.
- **A stack's tile has a hover card** in place of the browser's tooltip: the whole title, how many
  photos and videos, the days they cover, the description and the first eight pictures
  (`Timeline.stack_peek/4`, `timeline:stack_peek`, `assets/js/stack_peek.js`). Mouse only.

### Changed

- **A chapter is a tile among its photos, not a banner across the page.** In the first place of
  its days, the size of a photo: its cover with a bookmark ribbon in its colour, the name and the
  dates over it, the pencil on hover; the photos flow on after it. The calendar and the feed,
  which have no place for a tile, show it as a line as tall as a month's name. `layouts.js` keeps
  the first place for it in any style (`buildLayout(…, lead: true)`, `LEAD_STYLES`).
- **A fetch that ended well leaves the cards after ten seconds** (`Fetches.card_left_ms/1`); a
  failed or stopped one, or one where some files failed, stays for its *Try again*. The Fetches
  tab still lists them all.
- **The fetch dialog's rights box starts ticked** when the person's last confirmed fetch confirmed
  today's wording (`Fetches.rights_remembered?/1`); a new wording asks afresh.

## 0.5.0 - 2026-11-29

### Added

- Add a CDN tab for library settings. Owners can inherit the site default, use the serving buckets’ CDN mappings or turn delivery off, and choose public renditions independently. Signed-in-only and private delivery require an adapter with the corresponding access checks.

### Fixed

- The bookmark's marker no longer shows as a stray diamond in the top-left corner of a library
  with no photos: it starts hidden, shows only where there is a row to mark, and goes when the
  last photo does.
- CDN settings tab: a library that was deleted while its settings were open shows a note
  instead of crashing the page; a refused save keeps what was chosen in the form instead of
  resetting it; the labels are real field labels tied to their selects; and someone who may not
  change the choices is told who can. The tab's obsolete strings ("CDN connection", "Personal
  connection") are gone from the catalogues.
- README: the installation snippet asks for `phoenix_kit ~> 3.7`, which this package has needed
  since the CDN tab, and the library settings tabs are listed.
- Fetching from a link: a tool that exited the moment it started (a missing or broken yt-dlp,
  on a busy server) could crash the fetch with a `MatchError` instead of reporting its exit
  status. The runner asked the closed port for the tool's pid; it now carries on without one.
- Tests: PhoenixKit's internal PubSub is started once for the run. Starting it per test raced
  the previous test's shutdown and failed a random test now and then ("already started",
  "unknown registry").
- Content-Security-Policy: the styles the bundle adds to the page (the swipe viewer, its info
  panel, the stack strip, the place map, and the timeline's sheet in a browser without
  constructable stylesheets) take the page's nonce before they are inserted, so a host policy
  of `style-src 'self' 'nonce-…'` no longer drops them. The nonce comes from core's
  `window.PhoenixKitInternals.adoptStyle`; on a core without it nothing changes. The package
  has no inline `<script>`, `<style>` or event handler in its markup;
  `test/csp_inline_tags_test.exs` and `assets/test/csp.test.js` keep it that way.
- Documentation links: `mix docs` builds with no warnings. `migration_module/0` is
  documented, so `PhoenixKitPhotos.Migrations` links to it; the fetch config's `work_dir/1`
  and `available/0` are named in full (`PhoenixKitPhotos.Fetches.Config`); and the
  fetch schema is named `PhoenixKitPhotos.Fetches.Fetch`, not `PhoenixKitPhotos.Fetch`.

## 0.4.0 - 2026-11-15

Needs `phoenix_kit` 3.6 or later: stacks are core 3.6's `Stacks` and `stack_uuid`.

### Added

- Stacks: one tile in the timeline, ordered pages in the viewer, a stack picker,
  editing the cover/title/date, unstacking, and preserving stacks when copied or moved.
- Multilingual chapters and sub-chapters, with dated banners and a New chapter action
  in the timeline and uploader.
- Calendar view addresses, a day's sheet with navigation between days, a viewer bounded
  to that day, and copying links to a month or the place on screen.
- A swipe viewer info panel for titles, dates, places and optional comments, with editing
  for authorized users and per-library location/comment audiences. Optional place search
  and reverse geocoding (`PhoenixKitPhotos.Places`) are off by default.
- Clipboard pasting (including an iPad Paste button) and upload preview tiles that stay
  visible through saving and preview generation.
- `PhoenixKitPhotos.StoreUploadJob` (Oban queue `photo_uploads`): add
  `photo_uploads: 4` to the host's Oban queues. Without it, or on a page without
  `PhoenixKitPhotos.LiveUpdates`, the uploader stores inline as before.
- `config :phoenix_kit_photos, :staging_dir` (default `phoenix_kit_photos_staging` in
  the system temp directory; keep it on the same filesystem as Plug's temp files) and
  `:store_in_background` (`true`/`false` to force the choice).
- `PhoenixKitPhotos.StagingSweepJob`, scheduled by itself, removes staged files a
  crash left behind.
- `Uploads.precheck/4`: the cheap checks `store/4` starts with.
- `oban` as a direct dependency (it already came with PhoenixKit).
- **Fetching photos and videos from a link** (`PhoenixKitPhotos.Fetches`), off by
  default. A link pasted on a library page (or given to the uploader's new *From a
  link* field, or its Paste button on an iPad) is looked at on the server with
  yt-dlp (video sites) or gallery-dl (photo sites, plain file links): the dialog
  (`PhoenixKitPhotos.Components.LinkFetcher`) shows what was found, lets the person
  untick items of an album or playlist and choose a video's quality, and fetches only
  once they tick that they may keep a copy (when and which wording are recorded). The
  download runs in Oban (`PhoenixKitPhotos.Fetches.FetchJob`), one at a time per
  person, with progress on a card that follows it through refreshes; each file is
  stored as it arrives, titled and dated by its post, and keeps where it came from
  (shown in core's viewer through `file_info/1`). Cancel, retry of what is missing,
  a bell notification for a fetch of a minute or more, and **site logins**: a person's
  own cookies for a site that needs a login, kept to that site and encrypted
  (`PhoenixKitPhotos.Fetches.SiteLogins`, `PhoenixKitPhotos.Components.FetchList`).
  ⚠️ Every request goes through an egress proxy that refuses internal addresses
  (`:proxy`, e.g. smokescreen); without it fetching does not run. To turn it on: run
  `mix phoenix_kit.update` (this package's own migration chain, currently V3),
  add `photo_fetches: 3` to Oban's queues, install yt-dlp, gallery-dl and the proxy,
  and set `config :phoenix_kit_photos, PhoenixKitPhotos.Fetches, enabled: true,
  proxy: …` (keys in `PhoenixKitPhotos.Fetches.Config`). Mount `LinkFetcher` on the
  library page and pass the uploader `link_fetcher`.
- `PhoenixKitPhotos.Migrations`: the package's own migration chain
  (`migration_module/0`), so `mix phoenix_kit.update` writes its wrapper.
- `PhoenixKitPhotos.Timeline.shown_on/3`: the day the timeline lists a file on. That is
  its own `taken_on`, or for a page of a stack the day of the cover the reader sees. A
  host uses it to build a calendar day address, since a stack is one tile there.

### Fixed

- The info panel's stack pages, cover date and page count follow the reader's permissions,
  including Media users who may see only their own uploads. A change of reader or library
  rechecks cached details, and an old place-name lookup cannot overwrite a newer place.
- Swiping away and quickly back cancels the info panel's pending change of photo. Stack
  navigation keys leave text fields and the info panel's controls alone.
- Fetch cards and lists ignore another person's updates after the page's reader changes.
- Fetch size limits are checked on disk every second by the tool runner, including when
  the tool prints no progress or the job is busy storing another file.
- Cleanup schedules its next hourly run, even after the last upload or fetch. Fetch-only
  hosts run cleanup on `photo_fetches` without needing the `photo_uploads` queue.

- **A video picks up where it was when its storage link runs out.** A browser keeps
  reading the address it was redirected to, so when a storage's signed link expires
  mid-video a seek fails for good. On such a network error the viewer asks for the
  same file again (a fresh link) and goes back to the same moment, playing if it was,
  at most once a minute.

- **A video the swipe viewer opens on plays.** PhotoSwipe builds the first slide's
  video in its own `openingAnimationEnd` listener, after the viewer's, so the video
  was never given its file: play did nothing until the person swiped away and back.
  It now starts when it is built (`appendHeavyContent`); the snap engine starts a
  video whose slide arrived late; and a video's own play button chooses a file if
  none was chosen yet.

- An account whose email is not confirmed is now told so instead of "You may not add
  to this library". The page let it upload, and `StoreUploadJob`, which reads the
  account again, refused every file without saying why (nor logging it). The uploader
  now opens with *Check your email to continue*, the address the link went to and a
  way to have it sent again, in place of *Choose files*; files chosen, dropped or
  pasted anyway are turned away before they are sent, each with "Your email is not
  confirmed yet"; `Uploads.store/4`, `precheck/4` and the job answer
  `{:error, :email_unconfirmed}` (`Uploads.blocked/1`), and the job logs a refusal.

- The uploader no longer loses a photo when storage is slow. It stored each finished
  file while the page waited; a store over ~10 s made LiveView's client time out a push,
  disconnect and reload the page, which deleted the temp files of every upload in
  flight. A finished file is now moved out of LiveView's hands at once
  (`PhoenixKitPhotos.UploadStaging`) and stored by `PhoenixKitPhotos.StoreUploadJob`,
  retried for about 20 minutes while storage is down. The panel shows *Saving…* until
  it is stored.

- A bulk copy or move that fails for a file now says why in the log (the file and the
  error); the person was told "failed" and the log said nothing.

- **Fetching: cancel and Retry no longer race the job.** A fetch's status now changes
  only from the status it was in (`Fetches.transition/4`). A cancel that landed while a
  job was starting could be missed, and the whole collection still downloaded. A Retry
  pressed while the cancelled run was still stopping left the fetch "queued" with no
  job, and was then marked cancelled again. It now says "The last run is still
  stopping. Try again in a moment." Cancelling during the look no longer crashes the
  look's job.
- A signed-out visitor's 200-file download limit now counts files after stack covers
  become their stacks.
- A cookies.txt exported on a site's other name (`twitter.com` for `x.com`, `fb.com`)
  is now a login for that site. Before, all of its cookies were thrown away.
- A chapter whose cover is not a file of its library is saved without the cover
  instead of refused with "This chapter is no longer there."
- A fetch tool's 64 MB output cap now counts long lines whole.
- `Uploads.still_preparing/1` checks only the files it is asked about, not every made
  variant on the site.
- **Fetching: the 1 GiB file cap (`:max_file_bytes`) holds for every download.**
  yt-dlp and gallery-dl apply their size flags only when the response has a
  Content-Length and no Content-Encoding, so a chunked body or an HLS video was
  stored whole. The cap is now also checked on the bytes the tool reports, on the
  files in its folder, and again before a file is stored. Over the cap the tool is
  stopped and the fetch ends `too_big`. A file the tool had already reported when
  the person cancelled is still stored.
- Two chapters that both start on the 1st of a month no longer hide the earlier
  one's last day. The day before the 1st was read as a day of the previous month, so
  a July trip ended on the 30th.
- The test suite migrates its database to the resolved core's schema first
  (`PhoenixKit.Migration.ensure_current/2`). Dependencies are updated to core 3.6.0.

See `dev_docs/reviews/2026-11-15-since-0.3.0.md` and
`dev_docs/reviews/2026-11-15-release-recheck.md`.

## 0.3.0 - 2026-11-10

The first release on Hex. Requires Elixir `~> 1.18` and PhoenixKit `~> 3.5`.

### Added

- Timeline over one storage library, `{:library, uuid}`: virtualized and scrubbable,
  grouped by capture date, with pinch, ctrl+wheel and keyboard zoom, and new uploads
  shown in place.
- Eleven timeline styles with an animated change between them: Grid, Rows, Columns,
  Mosaic, Uncropped, Feed, Prints, Film, Honeycomb, Details and Calendar (each month as
  a wall calendar, with the week starting on the reader's region's first day).
- Multi-select by click, Shift-range, box drag, touch hold-and-slide, month, day,
  "this moment" and kind. Bulk actions: download (streamed ZIP), copy links, copy or
  move to another library, tag, trash with undo.
- API tools for the timeline (`PhoenixKitPhotos.Api`).
- A LiveView photo uploader: a floating + button, drag and drop of files and folders, a
  frontend concurrency control, SVG checked by its bytes, and camera RAW.
- A swipe viewer with interchangeable engines and a viewer setting per library. A
  photo's address opens the viewer.
- Library audiences and per-library viewer preferences, and bookmarks that survive
  reconnects, reloads and browser restarts.

### Fixed

- Before the release, a review fixed:
  - a LiveView crash on an out-of-range `timeline:range` position;
  - a crash in the download plug on malformed `ids`;
  - an N+1 in `photos.find_files`;
  - a removal guard that could hang the page or match uuids case-sensitively;
  - box selection scrolling on into blank space at the library's end;
  - box and touch selection ignoring the selection limit;
  - a leaked click listener;
  - keys acting under the style menu and the bulk dialog;
  - Monday-first calendars in Firefox everywhere;
  - every tile popping in on first load.

  See `dev_docs/reviews/2026-11-10-pre-release-0.3.0.md`.
