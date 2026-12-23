#!/usr/bin/env bash
# Starts the installed app with no display and an empty home, and expects it to
# stay up, open its database, and say nothing about its own QML.
set -uo pipefail
export HOME="$(mktemp -d)" QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software LC_ALL=C.UTF-8 QT_LOGGING_RULES='qt.qml.connections=false'
export XDG_DATA_HOME="$HOME/data" XDG_CONFIG_HOME="$HOME/config" XDG_RUNTIME_DIR="$HOME"
nooz --version || exit 1
timeout 12 nooz > "$HOME/log" 2>&1
status=$?
cat "$HOME/log"
[ "$status" -eq 124 ] || { echo "It stopped by itself, with $status."; exit 1; }
if grep -E '/usr/share/nooz/' "$HOME/log"; then echo "The QML complained."; exit 1; fi
find "$HOME/data" -name '*.sqlite' | grep . || { echo "No database was made."; exit 1; }
echo "It came up."
