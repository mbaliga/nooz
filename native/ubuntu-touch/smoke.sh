#!/usr/bin/env bash
# Starts the staged click as the phone would, with no display, and expects it to
# stay up, open its database under the click's own name, and not complain.
set -uo pipefail
cd "$(dirname "$0")/../build/click"
export HOME="$(mktemp -d)" QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software LC_ALL=C.UTF-8 QT_LOGGING_RULES='qt.qml.connections=false'
export XDG_DATA_HOME="$HOME/data" XDG_CACHE_HOME="$HOME/cache" XDG_CONFIG_HOME="$HOME/config" XDG_RUNTIME_DIR="$HOME"
timeout 15 qmlscene Main.qml > "$HOME/log" 2>&1
status=$?
cat "$HOME/log"
[ "$status" -eq 124 ] || { echo "It stopped by itself, with $status."; exit 1; }
if grep -E 'build/click/[^ ]*\.(qml|js):[0-9]+' "$HOME/log"; then echo "The QML complained."; exit 1; fi
find "$HOME/data" -path '*nooz.asoc*' -name '*.sqlite' | grep . || { echo "No database under the click's name:"; find "$HOME" -name '*.sqlite'; exit 1; }
echo "It came up."
