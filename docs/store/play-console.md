# Nooz — Play Console answer sheet

> Only the **deltas** from `Personal-Tracker/store/HOUSE_DEFAULTS.md`. Listing text
> lives in `fastlane/metadata/android/en-US/`.

| | |
|---|---|
| applicationId | `dev.asystemofcells.nooz` (already registered in Play, owner-decided 2026-07-20) |
| Flavors | `full` (Play, no applicationId suffix) · `foss` (F-Droid, `.foss` suffix) |
| Version at time of writing | `0.5.1` (versionCode `9`) |
| Category | **News & Magazines** |
| Tags | rss, feed reader, opml, news, offline, privacy |
| Contact email | `nooz@asystemofcells.com` |
| Website | `https://asystemofcells.com/nooz` |
| Privacy policy | `https://asystemofcells.com/nooz/privacy` |

## Deltas from the house defaults

### News app declaration — the one form only this app fills
- **Is your app a news app? YES.** Nooz is the only app in the house that answers
  yes, and answering it wrongly is a policy violation either way.
- Play will then ask for:
  - **Publisher name:** `A System of Cells`
  - **Is the app a news aggregator?** **Yes.** It aggregates third-party feeds the
    user adds; it publishes no journalism of its own.
  - **Do you employ or contract journalists?** No.
  - **Country of primary operation:** India.
  - A link to the publisher's site: `https://asystemofcells.com`.
- The honest framing to keep consistent everywhere: Nooz has **no editorial
  output**. It renders feeds the user chose. That is what makes the aggregator
  answer correct and keeps the listing copy ("it never claims to show all the
  news") consistent with the declaration.

### Data safety
**No data collected. No data shared.**

| Question | Answer |
|---|---|
| Collect or share any user data? | **No** |
| Encrypted in transit? | Yes (feed fetches are HTTPS where the source offers it) |
| Deletion? | Users can delete data in the app |

Why "No" is the right answer, item by item, because the app does make requests:

- **Feeds, articles and pictures** go straight from the phone to the publishers the
  user chose. Those servers see the user's IP address, exactly as a browser's
  request would show it. Nothing is transmitted to us; we run no server.
- **Today in History, dictionaries, models, GDELT**: the same, to Wikipedia, GitHub,
  WikDict, Hugging Face and GDELT, only once switched on or tapped. No user data is
  in the request.
- **The user's own AI key**: a sentence from an article goes to the provider the
  user configured, when they ask for a rewrite. Google's definition of "sharing"
  leaves out a transfer the user starts and reasonably expects, and of "collection"
  leaves out data that never reaches the developer.
- **On the device only**: the reading log. Google counts data processed only on the
  device as not collected. The app is out of Android's cloud backup
  (`allowBackup="false"`, `data_extraction_rules.xml`), so no copy goes to a Google
  account either.

There is no analytics, no crash reporting and no ad SDK in either flavor. The privacy
policy lists every request the app can make; if one is added, both change.

### Permissions
From the merged manifest of the build, not only the app's own file:

| Permission | Why | Play form? |
|---|---|---|
| `INTERNET` | The requests above. | No |
| `ACCESS_NETWORK_STATE` | Avoid a fetch when offline. | No |
| `WAKE_LOCK`, `RECEIVE_BOOT_COMPLETED` | WorkManager, for the hourly fetch. | No |
| `FOREGROUND_SERVICE` | Declared by WorkManager. Nooz starts no foreground service and declares no service type. | No |
| `DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` | AndroidX's own, private to the app. | No |

CI prints the merged list on every build and fails if one is added
(`tools/check_permissions.py`).

No sensitive-permission form. Notably absent, and deliberately so:
**no `POST_NOTIFICATIONS`**, because the app has no notifications at all. That is a
product rule, not an oversight, and the listing says so.

### Content rating
- Category `Reference, News, or Educational` is the better fit here than the house
  default of `Utility` — pick it for this app.
- **"Does the app provide access to unmoderated user-generated content or
  unrestricted internet browsing?"** Answer **No**: the user adds specific feed
  URLs, there is no in-app browser and no discovery of arbitrary web pages. If you
  ever add an in-app web view that follows arbitrary links, this answer changes.
- Everything else No. Expected rating **Everyone**.

### Ads
- No. The app additionally has no ad SDK in either flavor, and the `foss` flavor is
  built to have zero proprietary dependencies at all.

## F-Droid

`fastlane/metadata/android/en-US/` already serves F-Droid with no extra work, and
the `foss` flavor is built for it (zero proprietary or Play dependencies).

**The blocker is not the metadata, it is the licence.** The owner chose the PolyForm
Noncommercial License (`LICENSE`), and F-Droid only takes apps under an OSI- or
FSF-approved one. As things stand Nooz cannot be on F-Droid.

Anti-features to declare at that point: **none**. Nooz has no cloud provider, no
tracking and no non-free dependencies in the `foss` flavor.

## Pre-submit checklist

- [ ] Icon and feature graphic are **already present** in
      `fastlane/metadata/android/en-US/images/` (owner asset drop, 2026-07). Nothing
      to produce.
- [ ] `phoneScreenshots/` still empty. Run `scripts/capture_screenshots.sh` on a
      real device.
- [ ] Privacy page published at `asystemofcells.com/nooz/privacy` and readable
      logged out.
- [ ] The hosted policy matches `docs/store/privacy-policy.md` (rewritten 22 December
      2026: the earlier one said the app contacts nobody but the sources added, which
      stopped being true when dictionaries, models and Today in History arrived).
- [ ] Ship `bundleFullRelease`, not `bundleFossRelease` — only the `full` flavor
      carries the applicationId Play has registered.
- [ ] A device with an old `xyz.mdhv.riverwip.full` test build installed must
      uninstall first; Android treats the new applicationId as a different app.
