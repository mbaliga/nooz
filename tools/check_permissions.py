#!/usr/bin/env python3
"""
Fail if the app asks for a permission nobody decided on.

Libraries add permissions to the app silently: Android's manifest merger folds in
whatever each one declares. The privacy policy and the Play answers list what the
app asks for, so this compares the merged manifest with that list and stops when
one appears that is not on it.

    python3 tools/check_permissions.py app/build/intermediates/merged_manifests/.../AndroidManifest.xml
"""

import sys
import xml.etree.ElementTree as ET

ANDROID = "{http://schemas.android.com/apk/res/android}"

# Every entry here is explained in docs/store/privacy-policy.md and docs/store/play-console.md.
EXPECTED = {
    "android.permission.INTERNET",
    "android.permission.ACCESS_NETWORK_STATE",
    "android.permission.WAKE_LOCK",
    "android.permission.RECEIVE_BOOT_COMPLETED",
    "android.permission.FOREGROUND_SERVICE",
}
OWN_SUFFIX = ".DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION"


def main(paths: list[str]) -> int:
    if not paths:
        print(__doc__)
        return 2
    bad = False
    for path in paths:
        root = ET.parse(path).getroot()
        asked = {e.get(ANDROID + "name", "") for e in root.iter() if e.tag.startswith("uses-permission")}
        extra = {p for p in asked if p not in EXPECTED and not p.endswith(OWN_SUFFIX)}
        app = root.find("application")
        backup = app.get(ANDROID + "allowBackup") if app is not None else None
        print(f"{path}\n  allowBackup={backup}\n  " + "\n  ".join(sorted(asked)))
        if extra:
            print("  NOT EXPECTED:", ", ".join(sorted(extra)))
        if backup != "false":
            print("  allowBackup must stay false: the reading log is promised to stay on the phone")
        bad |= bool(extra) or backup != "false"
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
