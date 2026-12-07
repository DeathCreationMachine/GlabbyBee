#!/usr/bin/env python3
"""Export XCTAttachment screenshots from an .xcresult into <out>/<name>.png (Xcode 16+)."""
import re
import json, os, shutil, subprocess, sys, tempfile

result, out = sys.argv[1], sys.argv[2]
suffix = sys.argv[3] if len(sys.argv) > 3 else ""
os.makedirs(out, exist_ok=True)
tmp = tempfile.mkdtemp()
subprocess.check_call(["xcrun", "xcresulttool", "export", "attachments", "--path", result, "--output-path", tmp])
manifest = json.load(open(os.path.join(tmp, "manifest.json")))
count = 0
for test in manifest:
    for attachment in test.get("attachments", []):
        suggested = attachment.get("suggestedHumanReadableName", "")
        name = suggested.split("_0_")[0] if "_0_" in suggested else os.path.splitext(suggested)[0]
        if not re.match(r"^v\d+_", name):
            continue
        shutil.copy(os.path.join(tmp, attachment["exportedFileName"]), os.path.join(out, f"{name}{suffix}.png"))
        count += 1
print(f"Exported {count} screenshots to {out}")
