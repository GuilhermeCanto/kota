#!/usr/bin/env bash
# Regenerates the app icon committed at assets/AppIcon.prebuilt/AppIcon.icns from the drawing in
# assets/icon/render_icon.swift. Needs only the Command Line Tools (swift, sips, iconutil).
# Commit assets/icon/kota-1024.png and assets/AppIcon.prebuilt/AppIcon.icns after running it.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SOURCE="$ROOT_DIR/assets/icon/kota-1024.png"
OUT="$ROOT_DIR/assets/AppIcon.prebuilt"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

MASTER="$WORK/kota-1024.png"
swift "$ROOT_DIR/assets/icon/render_icon.swift" "$MASTER"

ICONSET="$WORK/AppIcon.iconset"
mkdir -p "$ICONSET"
for size in 16 32 128 256 512; do
  sips -z "$size" "$size" "$MASTER" --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
  double=$((size * 2))
  sips -z "$double" "$double" "$MASTER" --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
done

iconutil -c icns "$ICONSET" -o "$WORK/AppIcon.icns"
mkdir -p "$OUT"
cp "$MASTER" "$SOURCE"
cp "$WORK/AppIcon.icns" "$OUT/AppIcon.icns"
echo "Wrote $SOURCE and $OUT/AppIcon.icns"
