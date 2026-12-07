#!/usr/bin/env python3
"""Print `id=<udid>` and `name=<name>` for the best available simulator matching the preferred names."""
import json, subprocess, sys

preferred = sys.argv[1:] or ["iPhone 17 Pro Max", "iPhone 16 Pro Max", "iPhone 17 Pro", "iPhone 16 Pro"]
data = json.loads(subprocess.check_output(["xcrun", "simctl", "list", "devices", "available", "-j"]))
candidates = []
for runtime, devices in data["devices"].items():
    if "iOS" not in runtime:
        continue
    version = tuple(int(p) for p in runtime.rsplit("iOS-", 1)[-1].split("-") if p.isdigit())
    for device in devices:
        candidates.append((version, device))
candidates.sort(key=lambda item: item[0], reverse=True)
family = "iPad" if any(name.startswith("iPad") for name in preferred) else "iPhone"
for name in preferred:
    for version, device in candidates:
        if device["name"] == name:
            print(f"id={device['udid']}\nname={device['name']}")
            sys.exit(0)
for version, device in candidates:
    if device["name"].startswith(family):
        print(f"id={device['udid']}\nname={device['name']}")
        sys.exit(0)
sys.exit("No simulator found")
