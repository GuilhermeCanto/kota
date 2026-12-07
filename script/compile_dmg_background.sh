#!/usr/bin/env bash
set -euo pipefail

# Renders the DMG installer window background (assets/dmg/render_background.swift) at 1x and 2x and
# merges both into assets/dmg/background.tiff, which Finder picks the right size from.

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT_DIR="$ROOT_DIR/assets/dmg"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

swift "$OUT_DIR/render_background.swift" "$WORK/background.png" 1
swift "$OUT_DIR/render_background.swift" "$WORK/background@2x.png" 2
tiffutil -cathidpicheck "$WORK/background.png" "$WORK/background@2x.png" -out "$OUT_DIR/background.tiff" >/dev/null
echo "Wrote $OUT_DIR/background.tiff"
