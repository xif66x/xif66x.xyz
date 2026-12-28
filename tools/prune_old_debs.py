#!/usr/bin/env python3
"""Deletes old versions of a tool from debs/.

For every deb it reads Package, Version and Architecture from the deb itself.
Within each (Package, Architecture) group only the highest version is kept;
debs with an older version are deleted. Debs with the same version are all
kept (for example two builds of the same release for different jailbreaks).

While the file tools/keep-old-debs exists nothing is deleted.

Usage: python3 tools/prune_old_debs.py [--dry-run]
"""
import glob
import os
import subprocess
import sys
from collections import defaultdict

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DRY = "--dry-run" in sys.argv

if os.path.exists(os.path.join(ROOT, "tools", "keep-old-debs")):
    print("tools/keep-old-debs exists: old versions are kept")
    sys.exit()


def field(deb, name):
    return subprocess.run(["dpkg-deb", "-f", deb, name], capture_output=True, text=True).stdout.strip()


def newer(a, b):
    return subprocess.run(["dpkg", "--compare-versions", a, "gt", b]).returncode == 0


groups = defaultdict(list)
for deb in sorted(glob.glob(os.path.join(ROOT, "debs", "**", "*.deb"), recursive=True)):
    pkg, ver, arch = field(deb, "Package"), field(deb, "Version"), field(deb, "Architecture")
    if not (pkg and ver):
        print(f"skip (not a valid deb): {os.path.relpath(deb, ROOT)}")
        continue
    groups[(pkg, arch)].append((ver, deb))

removed = 0
for (pkg, arch), items in sorted(groups.items()):
    best = items[0][0]
    for ver, _ in items[1:]:
        if newer(ver, best):
            best = ver
    for ver, deb in items:
        if ver != best and newer(best, ver):
            print(f"{'would delete' if DRY else 'deleted'}: {os.path.relpath(deb, ROOT)}  ({pkg} {ver} < {best}, {arch})")
            if not DRY:
                os.remove(deb)
            removed += 1
print(f"old debs {'to delete' if DRY else 'deleted'}: {removed}")
