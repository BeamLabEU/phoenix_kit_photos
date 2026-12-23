# PhoenixKit Photos contributor guidance

## Design for every installation

Never hardcode a choice that can vary by installation, environment, library, or user. Read the choice from the settings of the site or person who owns it. Discover available options from the registry and each integration’s declared capabilities, respecting ownership and permissions. Keep vendor-specific behavior inside its adapter.

For example, a bucket’s **Configure CDN** action opens the CDN-capable integrations available to its owner, even when only one provider qualifies. Registering a second compatible provider should make it available without editing the bucket screen.

## Content-Security-Policy

The package has to work under a host policy that allows inline code by nonce only (`script-src 'self' 'nonce-…'; style-src 'self' 'nonce-…'`). The core floor in `mix.exs` (3.13) has `PhoenixKitWeb.CSP`; the helpers here still feature-detect it.

- **A `<style>` the bundle creates is stamped before it is inserted**: `adoptStyle(document.createElement("style"))`, from `assets/js/csp.js`. It calls core's `window.PhoenixKitInternals.adoptStyle` when the core in use has it and does nothing otherwise. Never write a `<style>` or `<script>` as a string for `innerHTML`, and create no `<script>`. Rebuild and commit the bundle (`mix assets.deploy`) after any change in `assets/js/`.
- **No inline event handlers** (`onclick=` …) in HEEx or in markup the JavaScript builds: no nonce covers an attribute. Use a `phx-` binding or a hook of the bundle.
- **No inline `<script>` or `<style>` in `lib/`** today. One that is added carries the nonce, read through a small helper that calls `PhoenixKitWeb.CSP.nonce/1` with `apply/3` behind `Code.ensure_loaded?/1` and `function_exported?/3` (core 3.7 has no such module; `nonce={nil}` renders no attribute).
- The lints: `test/csp_inline_tags_test.exs` (markup, sources and the built bundle) and `assets/test/csp.test.js` (the stamping itself).
- Not covered by a nonce: inline `style="…"` attributes (the host allows them with `style-src-attr 'unsafe-inline'`), and Leaflet and PhotoSwipe inside the bundle, which set styles through the DOM and create no `<style>` or `<script>`.

## Review files

- **Review files** (same rule as `phoenix_kit` core). Where a review goes depends on what was reviewed:

  | What was reviewed | Where the review goes |
  |---|---|
  | One pull request | `dev_docs/pull_requests/{year}/{pr_number}-{slug}/{AGENT}_REVIEW.md` |
  | A release (everything since the last release, before the next) | `dev_docs/release_reviews/{version}/{AGENT}_REVIEW.md` |
  | Anything else (direct commits, a batch of merges, a topic, a week) | `dev_docs/reviews/{YYYY-MM-DD}-{topic}/{AGENT}_REVIEW.md` |

- ⚠️ **`dev_docs/pull_requests/` holds pull requests only.** Every folder in it starts with a real PR number. A review of anything that is not one PR goes to `release_reviews/` or `reviews/`. A review of several PRs at once writes one file per PR there and its summary in `reviews/`.
- **Only `pull_requests/` has a `{year}/` level.** `release_reviews/` is by version (`1.2.0`, no `v`), `reviews/` by the day of the review and a topic (`2026-11-05-direct-commits`).
- **A release review is filed under the version it is for**, not under a date. The folder is made when the first review is written, and is used by every agent reviewing that release.
- **Each agent writes its own file** (`CLAUDE_REVIEW.md`, `CODEX_REVIEW.md`, `GEMINI_REVIEW.md`, …) and never edits another agent's. A second review of the same thing by the same agent is a new section in its own file, or a file with the date in its name (`CODEX_REVIEW_2026-11-21.md`). `FOLLOW_UP.md` beside the reviews records how each finding was resolved.
- **A review is written to its file, not only said in the chat.** A review that fixed things names the commits.
- **Severities:** `BUG - CRITICAL/HIGH/MEDIUM`, `IMPROVEMENT - HIGH/MEDIUM`, `NITPICK`.
