#!/usr/bin/env bash
# Brings the core and the fonts to where Xcode expects them. Needs Node 22 and Python 3.
set -euo pipefail
cd "$(dirname "$0")/.."
bash ../native/scripts/stage.sh
cp ../native/build/nooz.js NoozKit/Sources/NoozKit/Resources/nooz.js
mkdir -p Nooz/Fonts
for f in hyle_grotesk_classic_regular hyle_grotesk_classic_bold hyle_print_regular pt_serif_regular; do cp "../core/design/src/main/res/font/$f.ttf" Nooz/Fonts/; done
