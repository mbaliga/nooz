# Nooz for Ubuntu Touch and Linux

A native app: QML screens over a small core in plain JavaScript. No web view, no account, no server of
ours. The iPhone and iPad app in `apple/` runs the same core under its own SwiftUI screens.

| Where | What |
| --- | --- |
| `src/` | The core: feeds (RSS, RDF, Atom, JSON Feed), article text, topics, OPML, the SQLite store, fetching. No dependency, and only the JavaScript that Qt 5.12 speaks |
| `qml/` | The app: `pages/` and `parts/`, with `App.qml` holding the navigation and `Session.qml` holding the data |
| `ubuntu-touch/` | Lomiri's MainView around it, the Content Hub for sharing and opening files, and the click's own files. `identity.env` is the one place for the click's name |
| `linux/` | A window around it in C++, the desktop entry, and the `.deb` |
| `i18n/en.json` | Words only these apps use. Everything else comes from `i18n/strings`, the Android app's catalogue |
| `tests/` | The core and the bundle, with `node --test` |
| `qml-tests/` | The app itself on a real Qt, with a real database and a stand-in for the network |

## What it does

Sources from the catalogue of 141, by address (a feed, or a site that declares one) or from an OPML
file. The list, newest first, by topic, unread only, or searched, article text included. The whole
article, from the feed when the feed carries it and else from its page. Saved stories, which keep their
text when their source is removed. Offline, which makes no request at all, and "keep for offline",
which brings in the text of the newest unread stories after each fetch. Theme, face and size of type,
pictures on or off, language (untranslated words show in English), right-to-left. The Loom: what flowed
against what was read. A list and the story side by side where there is room.

## What it does not do that the Android app does

The Stand's newspaper pages, the lens and dictionary, translation, Flash, Cast, on-device or own-key
models, the globe and region map, Today in History, widgets, and the full Loom.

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
- **Links**: a link into a feed or article is only ever followed over https, and never into a private
  network. A name that merely resolves to a private address is not caught.
