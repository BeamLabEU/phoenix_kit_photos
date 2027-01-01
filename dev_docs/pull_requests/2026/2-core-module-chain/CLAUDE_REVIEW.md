# PR #2: Read the migration version through core's ModuleChain

- **Author:** mdon
- **Reviewed:** 2027-01-01, against phoenix_kit 3.15.0 (the release that carries `ModuleChain`)
- **Verdict:** merged, with the fixes below in the follow-up commit

The change is right, and it removes a real hazard: a failed read no longer looks like "not
installed", which `mix phoenix_kit.update` answers with a migration whose rollback drops the
tables. The marker format is unchanged. Core's `prefix!/1` accepts everything the old
`validated_prefix/1` accepted from core's callers (a keyword list, a map, no prefix).

## Findings

### IMPROVEMENT - HIGH: the new tests never ran (fixed)

The tests were tagged `:needs_unreleased_core` and excluded by default. That was right while
`ModuleChain` was unreleased; with the floor at 3.15.0 it would leave them switched off for good.
The tag and the exclusion in `test/test_helper.exs` are gone.

### IMPROVEMENT - HIGH: the behaviour the PR is for had no test (fixed)

The tests covered each marker form, which read the same before and after, but not an unreadable
catalog, the one thing that changed. Two tests now make the read fail (a query error, an exiting
pool) and assert `ModuleChain.UnreadableError`.

### BUG - MEDIUM: the documentation contradicted the code (fixed)

`migrated_version_runtime/1` still said "a pool that is not running answers 0 rather than
crashing the caller", directly above the new "raises, never answers 0".

### NITPICK: the marker was still written by hand (fixed)

The chain read the marker through core but built the `COMMENT ON TABLE` itself, in two places,
under a "Version marker" heading with nothing left below it. Both now go through
`ModuleChain.version_comment/3`, so one `@marker` definition serves reading and writing. The SQL
is the same.

## Deliberate difference, accepted

A negative marker reads 0 instead of the negative number. The chain never writes one.
