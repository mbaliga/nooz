# Privacy Policy — Nooz

> **This is the working copy, not the hosted one.** The URL Play Console points at
> is **https://asystemofcells.com/nooz/privacy**, a standalone page under
> `asystemofcells/apps/asoc-com/public/nooz/privacy/`. It sits in `public/`, which
> Astro copies verbatim, so no analytics script can reach it. Keep the two in sync
> by hand.

**Last updated: 22 December 2026**

Nooz is a news reader for Android (package `dev.asystemofcells.nooz`), made by
A System of Cells. This policy describes exactly what the app does with data.

## The short version

Nooz has no accounts, no advertising, no analytics and no tracking. We operate no
server for the app, so nothing you do in it reaches us. What you read, and what
you didn't, stays on your phone.

## What we collect

**Nothing.** No personal information, no device identifiers, no reading history, no
usage statistics, no crash reports. If the app crashes it writes a report to its
own private storage and shows it to you in Settings; it is never sent.

## What leaves your phone, and to whom

A request to a website carries your internet address and the name of the app
making it, as any request does. Nooz sends no cookies and no identifier of its own.

**While you use the app as it comes:**

- **Your sources.** The app fetches the feeds you added, about once an hour while
  you are online and whenever you ask it to.
- **The articles you open**, and the latest one, which rests at the edge of the
  Stand ready to read. The page is fetched from its publisher so that you can read
  the full text in the app.
- **Pictures** in those stories, from wherever the publisher keeps them. You can
  turn pictures off in Settings.

**Only if you switch it on or ask for it:**

- **Today in History** fetches one page a day from Wikipedia. Off until you turn it on.
- **Ask GDELT for this day**, in the Loom, appears only if you added GDELT, a public
  index of the news, as a source. It sends GDELT the day and that source's own search.
- **A dictionary** (from GitHub), **a translation dictionary** (from WikDict), or
  **a model** for Nooz Cast or for neutral rewrites (from Hugging Face), when you
  tap Download. Refreshing the list of models asks GitHub for it.
- **Your own AI provider**, if you enter an address and key for one. When you ask
  for a neutral rewrite, the sentence holding the phrase goes to that provider
  under your own account and its own terms. Without a key, rewrites run on your
  phone or not at all.
- **Links** you open leave Nooz for your browser.

None of these passes through us. Settings has an Offline switch that stops every
one of them.

## What is stored, and where

Your sources, settings, reading log, clippings and saved article text are kept in
the app's private storage on your phone. The app opts out of Android's cloud
backup, so none of it is copied to a Google account. If you move to a new phone and
choose to transfer your apps directly, they move with you, except your AI
provider's key, which is encrypted with a key held by the old phone's hardware.

The reading log is coarse on purpose: which story, when you opened it, and whether
you glanced, read part of it or finished it. It is what the Loom is drawn from. It
is never uploaded and never compared with anyone else's.

You can export everything as one file from Settings, and uninstalling Nooz deletes
all of it.

## What the app deliberately does not do

- No push notifications. The app does not ask for permission to send them.
- No engagement ranking, no streaks, no badges.
- No infinite scroll. Feeds end, and the app marks where.
- No account, and no way to create one.

## Permissions, and why each exists

| Permission | Why |
|---|---|
| `INTERNET` | To make the requests listed above. |
| `ACCESS_NETWORK_STATE` | To avoid attempting a fetch while offline. |
| `WAKE_LOCK`, `RECEIVE_BOOT_COMPLETED`, `FOREGROUND_SERVICE` | Added by Android's own background-work library, so the hourly fetch survives a restart and can finish. Nooz starts no foreground service. |

## Children

Nooz is not directed at children and collects no personal information from anyone,
including children.

## Changes

If this policy changes, the "Last updated" date above changes with it, and the
revised policy is published at this same URL.

## Contact

Nooz is made by **A System of Cells**. Questions about this policy or the app:
nooz@asystemofcells.com
