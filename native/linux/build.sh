#!/usr/bin/env bash
# Tests the app on Ubuntu 22.04's Qt 5.15 and builds its .deb there: the oldest
# Ubuntu the .deb supports, so that it links against nothing newer. Runs as root in
# a throwaway container; scripts/stage.sh has to have run.
#   docker run --rm -v "$PWD:/work" -w /work ubuntu:22.04 bash native/linux/build.sh
set -uo pipefail
export DEBIAN_FRONTEND=noninteractive
{ apt-get update && apt-get install -y --no-install-recommends \
  g++ cmake make dpkg-dev file python3 qtbase5-dev qtdeclarative5-dev qtdeclarative5-dev-tools qmlscene \
  qml-module-qtquick2 qml-module-qtquick-window2 qml-module-qtquick-controls2 qml-module-qtquick-templates2 \
  qml-module-qtquick-localstorage qml-module-qtquick-layouts qml-module-qtgraphicaleffects qml-module-qttest \
  libqt5svg5 libqt5sql5-sqlite fonts-dejavu-core fonts-noto-core desktop-file-utils appstream xvfb xauth; } > /tmp/apt.log 2>&1 || { tail -30 /tmp/apt.log; exit 1; }

echo "== The app, used as a reader would (Qt 5.15)"
failed=0
bash native/qml-tests/run.sh || failed=1

echo "== The .deb"
(
  set -e
  desktop-file-validate native/linux/dev.asystemofcells.nooz.desktop
  appstreamcli validate --no-net --explain native/linux/dev.asystemofcells.nooz.metainfo.xml
  rm -rf native/build/cmake
  cmake -S native/linux -B native/build/cmake -DCMAKE_INSTALL_PREFIX=/usr > /dev/null
  cmake --build native/build/cmake
  cd native/build/cmake
  cpack
  dpkg-deb --info ./*.deb
  dpkg-deb --contents ./*.deb
) || failed=1
exit "$failed"
