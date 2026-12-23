#!/usr/bin/env bash
# Checks an unsigned xcarchive: privacy manifest, bundle id as ruled, the core and the
# fonts present, no test fixtures, no ATS exceptions. macOS only (plutil).
set -euo pipefail
arc="${1:?path to .xcarchive}"
app="$(echo "$arc"/Products/Applications/*.app)"
[ -d "$app" ] || { echo "verify: no .app inside $arc" >&2; exit 1; }
id="$(plutil -extract CFBundleIdentifier raw "$app/Info.plist")"
[ "$id" = "com.asoc.nooz" ] || { echo "verify: bundle id is $id, want com.asoc.nooz" >&2; exit 1; }
[ -f "$app/PrivacyInfo.xcprivacy" ] || { echo "verify: PrivacyInfo.xcprivacy missing from bundle" >&2; exit 1; }
[ "$(plutil -extract NSPrivacyTracking raw "$app/PrivacyInfo.xcprivacy")" = "false" ] || { echo "verify: NSPrivacyTracking not false" >&2; exit 1; }
[ -n "$(find "$app" -name nooz.js)" ] || { echo "verify: the core is missing from bundle" >&2; exit 1; }
for f in $(plutil -extract UIAppFonts json -o - "$app/Info.plist" | tr '[]",' '    '); do
  [ -f "$app/$f" ] || { echo "verify: font $f missing from bundle" >&2; exit 1; }
done
widgets="$app/PlugIns/NoozWidgets.appex"
[ "$(plutil -extract CFBundleIdentifier raw "$widgets/Info.plist")" = "com.asoc.nooz.widgets" ] || { echo "verify: the widgets are missing from bundle" >&2; exit 1; }
[ -z "$(find "$widgets" -name nooz.js)" ] || { echo "verify: the widgets carry the engine, which they must not" >&2; exit 1; }
! grep -rq "one.example" "$app" || { echo "verify: the test fixtures shipped" >&2; exit 1; }
if plutil -extract NSAppTransportSecurity raw "$app/Info.plist" >/dev/null 2>&1; then
  echo "verify: NSAppTransportSecurity present; the app asks only for https" >&2; exit 1
fi
echo "verify: ok ($id)"
