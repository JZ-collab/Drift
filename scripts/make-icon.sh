#!/bin/sh
set -eu
ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)"
export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-/private/tmp/drift-clang-module-cache}"
export TMPDIR="${TMPDIR:-/private/tmp}"
ICON="$ROOT/Sources/Drift/Resources/AppIcon.svg"
SET="$ROOT/work/Drift.iconset"
PNG="$ROOT/work/Drift-1024.png"
mkdir -p "$ROOT/work" "$ROOT/Sources/Drift/Resources"
swift "$ROOT/scripts/DrawIcon.swift" "$PNG"
mkdir -p "$SET"
for SIZE in 16 32 64 128 256 512 1024; do
  sips -z "$SIZE" "$SIZE" "$PNG" --out "$SET/${SIZE}.png" >/dev/null
done
python3 "$ROOT/scripts/build_icns.py" "$SET" "$ROOT/Sources/Drift/Resources/AppIcon.icns"
mkdir -p "$ROOT/python/assets"
sips -z 512 512 "$PNG" --out "$ROOT/python/assets/drift.png" >/dev/null
rm -rf "$SET" "$PNG"
echo "Created Sources/Drift/Resources/AppIcon.icns"
