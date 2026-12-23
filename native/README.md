# Nooz for Ubuntu Touch and Linux

A native app: QML screens over a small core in plain JavaScript. No web view, no account, no server of
ours. The iPhone and iPad app in `apple/` runs the same core under its own SwiftUI screens.

| Where | What |
| --- | --- |
| `src/` | The core: feeds (RSS, RDF, Atom, JSON Feed), article text, topics, the front page, the lens, the Loom, the dictionary, OPML, the SQLite store, fetching. No dependency, and only the JavaScript that Qt 5.12 speaks |
| `qml/` | The app: `pages/` and `parts/`, with `App.qml` holding the navigation and `Session.qml` holding the data |
| `ubuntu-touch/` | Lomiri's MainView around it, the Content Hub for sharing and opening files, and the click's own files. `identity.env` is the one place for the click's name |
| `linux/` | A window around it in C++, the desktop entry, and the `.deb` |
| `i18n/en.json` | Words only these apps use. Everything else comes from `i18n/strings`, the Android app's catalogue |
| `tests/` | The core and the bundle, with `node --test` |
| `qml-tests/` | The app itself on a real Qt, with a real database and a stand-in for the network |

## What it does

**The front page** comes first: the lead with its picture, the newest from other sources, then each topic
in order of time, in one, two or three columns by the room there is. The rule is in `front.mjs` and is
short: the lead is the newest story with a picture among the newest six, the next few are the newest from
each of the next sources, and the topics follow in a fixed order. Nothing is ranked by what was read, and
the page ends. One press away is everything, newest first, by topic, unread only, or searched, article text
included.

**The lens** underlines charged wording in an article: hedges, intensifiers, loaded verbs, emotive
adjectives. The lists are read out of the Android app's `BiasLexicon.kt` when the apps are built, so there is
one list. A press on a mark says which list it is from; any word can be silenced, and a reader can add their
own. Off until switched on.

**The Loom**: a day, 7 or 30 days, stepped back as far as the 60 days on the device go. Woven, or in Contrast:
reach, each topic's share of what flowed beside its share of what was read, and where in the world the
reading came from.

**Today in History** and **the dictionary** are off until asked for. The first asks Wikipedia once a day. The
second downloads Webster's 1913 (22 MB) into the app's own database; then a long press, or a right click,
on any word gives its meaning with no network.

Sources from the catalogue of 141, by address (a feed, or a site that declares one) or from an OPML
file. The whole article, from the feed when the feed carries it and else from its page. Saved stories, which
keep their text when their source is removed. Offline, which makes no request at all, and "keep for offline",
which brings in the text of the newest unread stories after each fetch. Theme, face and size of type,
pictures on or off, language (untranslated words show in English), right-to-left.

## What it does not do that the Android app does

- Left out: Flash, Cast, translation, own-key and downloaded models, the globe and the region map.
- Not here yet: turning an article's pages, newspaper columns inside an article, sharing a story as a
  newspaper clipping, any range of days in the Loom beyond the three, and widgets on Ubuntu Touch and Linux.
- A neutral rewrite exists on iPhone and iPad only (`apple/README.md`).

## Build and test

```bash
bash native/scripts/stage.sh            # Node 22 and Python 3; installs nothing
node --test native/tests/*.test.mjs
bash native/qml-tests/run.sh            # needs qmltestrunner and the QML modules in native.yml

cmake -S native/linux -B build-linux -DCMAKE_INSTALL_PREFIX=/usr && cmake --build build-linux
(cd build-linux && cpack)               # nooz_<version>_<arch>.deb
click build native/build/click          # nooz.asoc_<version>_all.click, unsigned
```

`.github/workflows/native.yml` does all of it and keeps the packages for a week. Nothing is published.

## Before a store

- **OpenStore**: the click's name cannot change after the first upload. `nooz.asoc` is provisional, and
  the maintainer in `identity.env` is a placeholder.
- **Licence**: Nooz is source-available for noncommercial use, so it cannot be filed as open source.
- **Privacy**: the hosted policy has to carry the section on these apps from `docs/store/privacy-policy.md`.
- **Words**: about 100 strings are in English only (`i18n/en.json`). `tools/i18n/generate.py` turns translations into
  Android's files; it does not make them.
- **Links**: a link into a feed or article is only ever followed over https, and never into a private
  network. A name that merely resolves to a private address is not caught.
