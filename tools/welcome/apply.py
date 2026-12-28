#!/usr/bin/env python3
"""Adds the welcome banner to every deb in debs/ whose package is in tools.json.

Usage: python3 tools/welcome/apply.py <folder with the built *Welcome.dylib files>

Each deb is replaced by one with <id>Welcome.dylib + .plist next to the other tweaks
and the last number of the version raised, so installed users get it as an update.
A deb that already has this same banner, or whose dylib is not in the folder, is left alone.
"""
import filecmp
import glob
import json
import os
import plistlib
import re
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
DEBS = os.path.join(HERE, "..", "..", "debs")
TOOLS = json.load(open(os.path.join(HERE, "tools.json"), encoding="utf-8"))
TWEAKS = "Library/MobileSubstrate/DynamicLibraries"


def bump(version):
    parts = version.split(".")
    if len(parts) < 3:
        return version + ".1"
    parts[-1] = str(int(parts[-1]) + 1)
    return ".".join(parts)


for deb in sorted(glob.glob(os.path.join(DEBS, "*.deb"))):
    name = os.path.basename(deb)
    pkg = subprocess.run(["dpkg-deb", "-f", deb, "Package"], capture_output=True, text=True, check=True).stdout.strip()
    tool = TOOLS.get(pkg)
    if not tool:
        print(f"skip {name}: not in tools.json")
        continue
    built = os.path.join(sys.argv[1], tool["id"] + "Welcome.dylib")
    if not os.path.exists(built):
        print(f"skip {name}: {os.path.basename(built)} was not built")
        continue
    with tempfile.TemporaryDirectory() as tmp:
        root = os.path.join(tmp, "root")
        subprocess.run(["dpkg-deb", "-R", deb, root], check=True)
        prefix = "var/jb" if os.path.isdir(os.path.join(root, "var/jb")) else ""
        folder = os.path.join(root, prefix, TWEAKS)
        dylib = os.path.join(folder, tool["id"] + "Welcome.dylib")
        if os.path.exists(dylib) and filecmp.cmp(built, dylib, shallow=False):
            print(f"skip {name}: already has it")
            continue
        os.makedirs(folder, exist_ok=True)
        shutil.copyfile(built, dylib)
        os.chmod(dylib, 0o755)
        filt = os.path.join(folder, tool["id"] + "Welcome.plist")
        with open(filt, "wb") as f:
            plistlib.dump({"Filter": {"Bundles": tool["bundles"]}}, f)
        os.chmod(filt, 0o644)

        path = os.path.join(root, "DEBIAN", "control")
        control = open(path, encoding="utf-8").read()
        old = re.search(r"^Version: *(\S+)", control, re.M).group(1)
        new = bump(old)
        control = re.sub(r"^Version:.*$", f"Version: {new}", control, count=1, flags=re.M)
        if not re.search(r"^Depends:.*(mobilesubstrate|ellekit)", control, re.M):  # an app, not a tweak
            control = re.sub(r"^(Depends:.*)$", r"\1, mobilesubstrate", control, count=1, flags=re.M)
        size = sum(os.path.getsize(os.path.join(d, f)) for d, _, fs in os.walk(root) for f in fs) // 1024
        control = re.sub(r"^Installed-Size:.*$", f"Installed-Size: {size}", control, flags=re.M)
        open(path, "w", encoding="utf-8").write(control)

        out = os.path.join(DEBS, name.replace(f"_{old}_", f"_{new}_"))
        subprocess.run(["dpkg-deb", "--root-owner-group", "-Zgzip", "-b", root, os.path.join(tmp, "new.deb")],
                       check=True, stdout=subprocess.DEVNULL)
        os.remove(deb)
        shutil.move(os.path.join(tmp, "new.deb"), out)
        print(f"{pkg} {old} -> {new}: {os.path.basename(out)}")
