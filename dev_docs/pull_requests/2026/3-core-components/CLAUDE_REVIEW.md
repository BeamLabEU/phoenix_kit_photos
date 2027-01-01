# PR #3: Use core components in place of hand-built ones

- **Author:** mdon
- **Reviewed:** 2027-01-01, against phoenix_kit 3.15.0
- **Verdict:** merged, with the fixes below in the follow-up commit

## Checked

- **Month and weekday names.** Every Estonian and Russian name removed from this package's
  catalogue was compared with core's 3.15.0 catalogue, the in-date forms included: identical.
  Nothing renders them under a locale set for this package's Gettext backend alone
  (`Fetches.Notify` does set one, and writes no dates).
- **The bulk dialog.** `JS.push` with `target: @myself` keeps the cancel event on the component.
  The keyboard code looks for `[role='dialog']` in the timeline, which core's `<dialog>` carries,
  so Escape closes the dialog and keeps the selection. `dialogOpen()` (`dialog:modal`) now sees
  this dialog too. The heading's id is the one core's `aria-labelledby` names.
- **The selects.** The hooks find them by data attribute or id, which stayed on the `<select>`.
- **The floor.** `Date.month_name/2`'s `:in_date` form is new in 3.15.0, so the floor is needed.

## Findings

### BUG - MEDIUM: five refusal tests could no longer fail (fixed)

`test/photo_timeline_selection_test.exs` proves that a forged or refused event opens no dialog with
`refute html =~ "modal-open"`. Core's modal never renders that class, so after this PR those lines
passed whatever the server did. They now look for the dialog's id. A new test covers the dialog
itself: it is core's `PkDialog`, its close command is the cancel event aimed at the component, and
Cancel takes it away without trashing anything.

### IMPROVEMENT - MEDIUM: the CDN selects stretched across the page (fixed)

Core's `<.select>` is `w-full`; daisyUI's own select stops at 20rem. In the CDN settings, a wide
single column, both selects grew to the full width. `max-w-xs` (20rem) restores the old size.

### IMPROVEMENT - MEDIUM: documentation still named the old core (fixed)

`README.md`'s install snippet said `>= 3.14.1` and `AGENTS.md` said the floor was 3.14.

### NITPICK: wrapped selects were not re-indented (fixed)

`chapter_edit.ex`, `photo_uploader.ex` and `viewer_picker.ex`. `mix format` has no HEEx plugin here,
so the gate does not catch it.

## Behaviour to know about

- Once something was typed in the bulk dialog, the first Escape or backdrop click is refused and a
  second one within a few seconds closes it (core's default `close_guard`). Cancel closes at once.
  The PR text mentions Escape but not this. It protects typed tags and dates, so it stays.
- The dialog opens through core's `PkDialog` hook, so a host has to load 3.15.0's
  `phoenix_kit.js`, as core's own changelog asks.

## Merge

`mix.lock` conflicted with the later "Lib upgrades" on `main`. The newer versions from `main` were
kept (`mdex` 0.16.2, `mdex_native` 0.5.2), without `comeonin`, which nothing uses any more.
