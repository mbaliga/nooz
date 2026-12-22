#!/usr/bin/env bash
# Runs tst_core.qml and tst_nooz.qml on the Qt that is installed. Run scripts/stage.sh first.
# Any warning from our own QML fails it: a binding that is undefined is a bug here.
set -uo pipefail
cd "$(dirname "$0")"
rm -rf shots; mkdir shots
python3 server.py & server=$!
trap 'kill $server' EXIT
runner="$(command -v qmltestrunner || ls /usr/lib/*/qt5/bin/qmltestrunner /usr/lib/qt5/bin/qmltestrunner 2>/dev/null | head -1)"
# With an X server that draws to nowhere there are pictures; without one, no less is tested.
screen=()
if command -v xvfb-run > /dev/null; then screen=(xvfb-run -a -s '-screen 0 1280x1024x24'); else export QT_QPA_PLATFORM=offscreen; fi
export QT_QUICK_BACKEND=software QT_LOGGING_RULES='qt.qml.connections=false'
status=0
for t in tst_core.qml tst_nooz.qml; do
  "${screen[@]}" "$runner" -input "$t" 2>&1 | tee "run-$t.log"
  [ "${PIPESTATUS[0]}" -eq 0 ] || status=1
done
cat run-*.log > run.log
if grep -E '(build/linux/(qml|build)|qml-tests)/[^ ]*:[0-9]+(:[0-9]+)?: .*(Error|Unable|Cannot|undefined|not defined|loop|not a type)' run.log; then
  echo "The QML complained."
  status=1
fi
exit "$status"
