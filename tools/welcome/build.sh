#!/bin/bash
# Builds <id>Welcome.dylib for every tool in tools.json. Needs macOS with Xcode and jq.
# Usage: build.sh <out dir> [iphoneos|iphonesimulator]
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd); root=$here/../..
out=$1; sdk=${2:-iphoneos}
mkdir -p "$out"
if [ "$sdk" = iphoneos ]; then flags="-arch arm64 -arch arm64e -miphoneos-version-min=14.0"
else flags="-arch arm64 -arch x86_64 -mios-simulator-version-min=15.0"; fi
jq -r 'to_entries[] | [.key, .value.id, .value.name, .value.icon, .value.tint, (.value.prefs // "")] | @tsv' "$here/tools.json" |
while IFS=$'\t' read -r pkg id name icon tint prefs; do
  tmp=$(mktemp -d)
  sips -z 168 168 "$root/$icon" --out "$tmp/xw_icon" >/dev/null
  { echo "#define XW_NAME @\"$name\""
    echo "#define XW_KEY @\"xif66x.welcome.$pkg\""
    echo "#define XW_TINT 0x${tint#\#}"
    if [ -n "$prefs" ]; then echo "#define XW_PREFS @\"$prefs\""; fi
    echo "#define XWCard XWCard_$id"
    echo "#define XWWindow XWWindow_$id"
    echo "#define XWController XWController_$id"
    (cd "$tmp" && xxd -i xw_icon) | sed 's/^unsigned/static const unsigned/'
  } > "$tmp/config.h"
  # shellcheck disable=SC2086
  xcrun -sdk "$sdk" clang $flags -dynamiclib -fobjc-arc -Os -Wall -Werror -Wno-arc-performSelector-leaks -Wno-undeclared-selector \
    -I"$tmp" -framework UIKit -framework Foundation -framework QuartzCore -framework CoreGraphics \
    -install_name "@rpath/${id}Welcome.dylib" -o "$out/${id}Welcome.dylib" "$here/Welcome.m"
  strip -x "$out/${id}Welcome.dylib"
  codesign -f -s - "$out/${id}Welcome.dylib"
done
