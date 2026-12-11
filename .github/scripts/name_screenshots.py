"""Copies screenshots exported by `xcresulttool export attachments` to readable file names.

Usage: name_screenshots.py RAW_DIR OUT_DIR. RAW_DIR holds manifest.json plus files with generated names; each
manifest entry gives the attachment's suggested human-readable name (the name set in the UI test).
"""
import json
import os
import re
import shutil
import sys

raw, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
with open(os.path.join(raw, "manifest.json")) as f:
    manifest = json.load(f)

copied = 0
for test in manifest:
    for item in test.get("attachments", []):
        source = os.path.join(raw, item["exportedFileName"])
        name = item.get("suggestedHumanReadableName") or item["exportedFileName"]
        # Xcode appends "_0_<UUID>" to the given name; keep the readable part.
        name = re.sub(r"_\d+_[0-9A-Fa-f-]{36}", "", name)
        if not os.path.splitext(name)[1]:
            name += os.path.splitext(source)[1]
        shutil.copy(source, os.path.join(out, os.path.basename(name)))
        copied += 1
print(f"{copied} screenshots")
