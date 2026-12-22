#!/usr/bin/env bash
# Runs tst_nooz.qml on the Qt that is installed. Run scripts/stage.sh first.
# Any warning from our own QML fails it: a binding that is undefined is a bug here.
set -uo pipefail
cd "$(dirname "$0")"
rm -rf shots; mkdir shots
python3 server.py & server=$!
trap 'kill $server' EXIT
runner="$(command -v qmltestrunner || ls /usr/lib/*/qt5/bin/qmltestrunner /usr/lib/qt5/bin/qmltestrunner 2>/dev/null | head -1)"
export QT_QPA_PLATFORM="${QT_QPA_PLATFORM:-offscreen}" QT_QUICK_BACKEND=software QT_LOGGING_RULES='qt.qml.connections=false'
"$runner" -input tst_nooz.qml 2>&1 | tee run.log
status=${PIPESTATUS[0]}
if grep -E '(build/linux/(qml|build)|qml-tests)/[^ ]*:[0-9]+(:[0-9]+)?: .*(Error|Unable|Cannot|undefined|not defined|loop|not a type)' run.log; then
  echo "The QML complained."
  status=1
fi
exit "$status"
