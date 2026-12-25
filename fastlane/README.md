# fastlane/

Store-listing metadata for both Google Play and F-Droid.

`fastlane/metadata/android/<locale>/` is a single, shared convention both
[F-Droid][fdroid-docs] (which reads it directly from an app's own source repo) and
Google Play (via fastlane's `supply`, or the Triple-T Gradle Play Publisher plugin)
understand, so one directory serves both listings.

The house-wide answers, publisher identity and deploy runbook live in
`Personal-Tracker/store/`. This app's own deltas are in `docs/store/play-console.md`.

## Status

- `title.txt` — **"Nooz"**, the owner's decision (D5, 2026-07-10). No longer a
  placeholder.
- `short_description.txt`, `full_description.txt` — written and current.
- `changelogs/<versionCode>.txt` — Play needs a file named for the exact versionCode
  being shipped; `9` matches the current `versionCode = 9`. `8` was built and never
  given notes of its own, so `9` covers it.
- `images/icon.png` — generated from the owner's artwork (`tools/icon/master.png`) by
  `tools/icon/generate.py`. Replace the master and re-run rather than editing it.
- `images/featureGraphic.png` — **present** (owner asset drop, 2026-07). See
  `images/README.md`.
- `images/phoneScreenshots/` — **empty.** Needs a real device; run
  `scripts/capture_screenshots.sh`.

Limits Play enforces: title 30 characters, short description 80, full description
4000, each changelog 500. `tools/check_listing.py` measures them, and CI runs it.

## F-Droid

The source is under the PolyForm Noncommercial License (`LICENSE`), the owner's
decision. F-Droid only takes apps under an OSI- or FSF-approved licence, so it will
not include Nooz as things stand. The `foss` flavor still builds and is still free
of proprietary dependencies. Play is unaffected.

[fdroid-docs]: https://f-droid.org/docs/All_About_Descriptions_Graphics_and_Screenshots/
