#!/usr/bin/env python3
"""What a reviewer would bounce, and what this repo does not allow, in a staged click.

    python3 native/ubuntu-touch/check_click.py native/build/click
"""
import json
import re
import sys
from pathlib import Path

GROUPS = {"networking", "content_exchange", "content_exchange_source"}
SHIPPED = {".qml", ".js", ".json", ".desktop", ".apparmor", ".ttf", ".png", ".txt"}
CALLS_HOME = r"google-analytics|googletagmanager|sentry\.io|crashlytics|mixpanel|segment\.io|plausible\.io|posthog|datadoghq"


def problems(root):
    out = []
    manifest = json.loads((root / "manifest.json").read_text())
    if re.search(r"@[A-Z_]+@", "".join(p.read_text() for p in root.iterdir() if p.is_file() and p.suffix in {".qml", ".json", ".desktop"})):
        out.append("an @TOKEN@ was not filled in")
    if not re.fullmatch(r"[a-z0-9][a-z0-9.+-]*", manifest["name"]):
        out.append(f"not a click name: {manifest['name']}")
    if manifest["architecture"] != "all":
        out.append("pure QML is architecture 'all'")
    if f'applicationName: "{manifest["name"]}"' not in (root / "Main.qml").read_text():
        out.append("applicationName is not the click name, so the app could not write its own data")
    for hook in manifest["hooks"].values():
        out += [f"missing {f}" for f in hook.values() if not (root / f).is_file()]

    policy = json.loads((root / "nooz.apparmor").read_text())
    if set(policy) != {"policy_groups", "policy_version"} or set(policy["policy_groups"]) != GROUPS:
        out.append(f"AppArmor asks for something other than {sorted(GROUPS)}")

    desktop = (root / "nooz.desktop").read_text()
    start = re.search(r"^Exec=qmlscene \$@ (\S+)$", desktop, re.M)
    icon = re.search(r"^Icon=(\S+)$", desktop, re.M)
    for what, m in (("Exec", start), ("Icon", icon)):
        if not m or not (root / m.group(1)).is_file():
            out.append(f"{what} names no file in the click")

    for p in root.rglob("*"):
        if not p.is_file():
            continue
        if p.suffix not in SHIPPED:
            out.append(f"should not ship: {p.relative_to(root)}")
        if p.suffix in {".qml", ".js"} and re.search(CALLS_HOME, p.read_text(), re.I):
            out.append(f"names an analytics service: {p.relative_to(root)}")
    return out


if __name__ == "__main__":
    found = problems(Path(sys.argv[1]))
    for f in found:
        print("  -", f)
    print("click:", "not ready" if found else "ok")
    sys.exit(1 if found else 0)
