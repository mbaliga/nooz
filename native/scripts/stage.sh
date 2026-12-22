#!/usr/bin/env bash
# Lays out what ships, once for each platform: build/click and build/linux, each with
#   Main.qml  qml/  build/{nooz,worker}.js  fonts/
# Needs Node 22 and Python 3, and installs nothing.
set -euo pipefail
cd "$(dirname "$0")/.."
version="$(tr -d '[:space:]' < VERSION)"

node scripts/data.mjs
node scripts/bundle.mjs

for to in build/click build/linux; do
  rm -rf "$to"
  mkdir -p "$to/build" "$to/fonts"
  cp -r qml "$to/qml"
  cp build/nooz.js build/worker.js "$to/build/"
  for f in hyle_grotesk_classic_regular hyle_grotesk_classic_bold hyle_print_regular hyle_print_heavy pt_serif_regular; do
    cp "../core/design/src/main/res/font/$f.ttf" "$to/fonts/"
  done
done

cp linux/Main.qml build/linux/
cp ../web/icons/icon-512.*.png build/icon.png

identity() { sed -n "s/^$1=//p" ubuntu-touch/identity.env; }
for f in Main.qml manifest.json.in; do
  sed -e "s/@CLICK_NAME@/$(identity CLICK_NAME)/" -e "s/@CLICK_FRAMEWORK@/$(identity CLICK_FRAMEWORK)/" -e "s/@CLICK_MAINTAINER@/$(identity CLICK_MAINTAINER)/" \
    -e "s/@VERSION@/$version/" "ubuntu-touch/$f" > "build/click/${f%.in}"
done
cp ubuntu-touch/ContentHub.qml ubuntu-touch/nooz.apparmor ubuntu-touch/nooz.desktop build/click/
cp ../web/icons/icon-512.*.png build/click/icon.png
python3 ubuntu-touch/check_click.py build/click
