# Nooz for iPhone and iPad

SwiftUI screens over the core in `native/src`, which runs in the system's own JavaScriptCore. No web
view, no third-party code, no account, no server of ours.

| Where | What |
| --- | --- |
| `NoozKit/` | A Swift package. `NoozKit`: the core, SQLite for its store, URLSession for its requests. `NoozGlance`: the little that the widgets may know. Tested on macOS |
| `Nooz/Sources/` | The app: the front page, the list, the article and its lens, the Loom, saved stories, sources, settings |
| `Nooz/Shared/` | What the app and the widgets both draw |
| `NoozWidgets/` | Two widgets, for the newest headlines and today's Loom, drawn from one file the app leaves. No engine and no network in them |
| `NoozUITests/` | The app used on a simulator, with a stand-in for the network |
| `Config/Identity.xcconfig` | The bundle id, `com.asoc.nooz`, and the version. No team, no signing |
| `scripts/stage.sh` | Brings the core and the fonts in, from `native/` and the Android app |

It does what `native/README.md` lists for the other two, with the system's own list, search, share sheet,
file picker, text sizes and split view. On an iPad the front page has the whole screen, and a story opens
with the list beside it. It fetches only while it is open. Its database is left out of backups, as the
Android app's is.

**The neutral rewrite.** Where Apple's on-device model is there (iOS 26 with Apple Intelligence on), a mark's
sheet offers a plainer sentence. The core refuses one that adds or loses a number, a name or a negation
(`guard.mjs`, the Android app's `FidelityGuard`), and it is shown beside the original, never put in its place.
Where the model is not there, neither is the button.

## Build

```bash
bash apple/scripts/stage.sh             # Node 22 and Python 3
swift test --package-path apple/NoozKit
cd apple && xcodegen generate && open Nooz.xcodeproj
```

`.github/workflows/ios.yml` does the same with Xcode 26, uses the app on an iPhone and an iPad simulator, and
makes an unsigned archive. `.github/workflows/ios-release.yml`, run by hand, signs one and uploads it to
TestFlight. It has never run.

## What waits for the owner

- The Apple Developer Program, then the four secrets that `ios-release.yml` names, in a protected GitHub
  environment. None of that is in this repo. `docs/store/app-store.md` has the steps and the listing.
- A check on a real iPhone and iPad.
- The licence on the listing: source-available, noncommercial.
