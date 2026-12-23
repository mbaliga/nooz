#!/usr/bin/env bash
# Installs the .deb on a bare Ubuntu, so that every dependency has to be a real one,
# and starts it. Runs as root in a throwaway container.
set -euo pipefail
. /etc/os-release
echo "== $PRETTY_NAME"
export DEBIAN_FRONTEND=noninteractive
{ apt-get update && apt-get install -y --no-install-recommends ./native/build/cmake/nooz_*.deb; } > /tmp/apt.log 2>&1 || { tail -40 /tmp/apt.log; exit 1; }
bash native/linux/smoke.sh
