#!/bin/bash
# Builds MinikNotify.release.a / MinikNotify.debug.a (arm64, iphoneos) against Godot engine headers.
# Usage: build.sh <godot-source-dir-with-generated-headers> <out-dir>
set -euo pipefail
GODOT_SRC="$1"
OUT="$2"
HERE="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$OUT"
SDK="$(xcrun --sdk iphoneos --show-sdk-path)"

COMMON=(-x objective-c++ -std=gnu++17 -arch arm64 -isysroot "$SDK" -miphoneos-version-min=14.0
  -fobjc-arc -fno-rtti -w
  -DIOS_ENABLED -DUNIX_ENABLED -DTYPED_METHOD_BIND -DPTRCALL_ENABLED
  -I"$GODOT_SRC" -I"$GODOT_SRC/platform/ios" -I"$GODOT_SRC/thirdparty")

for target in release debug; do
  if [ "$target" = "debug" ]; then
    DEFS=(-DDEBUG_ENABLED -DDEBUG_METHODS_ENABLED -O0 -g)
  else
    DEFS=(-DNDEBUG -O2)
  fi
  obj="$OUT/minik_notify.$target.o"
  clang++ "${COMMON[@]}" "${DEFS[@]}" -c "$HERE/minik_notify.mm" -o "$obj"
  libtool -static -o "$OUT/MinikNotify.$target.a" "$obj"
  rm -f "$obj"
done
ls -la "$OUT"
nm -gU "$OUT/MinikNotify.release.a" | grep -i minik_notify
