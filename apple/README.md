# Nooz for iPhone and iPad

SwiftUI screens over the core in `native/src`, which runs in the system's own JavaScriptCore. No web
view, no third-party code, no account, no server of ours.

| Where | What |
| --- | --- |
| `NoozKit/` | A Swift package: the core, SQLite for its store, URLSession for its requests. Tested on macOS |
| `Nooz/Sources/` | The app: the list, the article, saved stories, sources, settings, the Loom |
| `NoozUITests/` | The core loop on a simulator, with a stand-in for the network |
| `Config/Identity.xcconfig` | The bundle id, `com.asoc.nooz`, and the version. No team, no signing |
| `scripts/stage.sh` | Brings the core and the fonts in, from `native/` and the Android app |

It does what `native/README.md` lists for the other two, with the system's own list, search, share sheet,
file picker, text sizes and split view, and lacks the same things. It fetches only while it is open.

## Build

```bash
bash apple/scripts/stage.sh             # Node 22 and Python 3
swift test --package-path apple/NoozKit
cd apple && xcodegen generate && open Nooz.xcodeproj
```

`.github/workflows/ios.yml` does the same, uses the app on an iPhone and an iPad simulator, and makes an
unsigned archive.

## What waits for the owner

- The Apple Developer Program, then a team, certificates and a signing lane with its secrets in a
  protected GitHub environment. None of that is in this repo.
- A check on a real iPhone and iPad.
- App Store Connect: the privacy answers are "no data collected", which `Nooz/PrivacyInfo.xcprivacy`
  says too. Apple itself collects crash reports from TestFlight and store builds if a person allows it.
- The licence on the listing: source-available, noncommercial.
