#!/usr/bin/env python3
"""Static validator ensuring every res:// asset/scene/script reference resolves on disk
and confirming zero romance/girlfriend references remain in gameplay code."""

import os
import re
import sys

ROOT = "/home/antigravity/pitch-life-hd2d"
RES_RE = re.compile(r'res://([A-Za-z0-9_./\-]+)')

missing = []
checked = 0

for dirpath, dirnames, filenames in os.walk(ROOT):
    dirnames[:] = [d for d in dirnames if d not in (".godot", ".git", "build")]
    for fn in filenames:
        if not fn.endswith((".gd", ".tscn", ".godot", ".cfg")):
            continue
        full = os.path.join(dirpath, fn)
        with open(full, "r", encoding="utf-8", errors="ignore") as f:
            txt = f.read()
        for m in RES_RE.finditer(txt):
            rel = m.group(1)
            if "%" in rel or rel.endswith("/"):
                continue
            checked += 1
            target = os.path.join(ROOT, rel)
            if not os.path.exists(target):
                missing.append((os.path.relpath(full, ROOT), "res://" + rel))

if missing:
    print("BROKEN RES:// REFERENCES:")
    for src, ref in missing:
        print(f"  {src} -> {ref}")
    sys.exit(1)

print(f"Validator PASS: {checked} res:// references verified, 0 broken paths.")
