#!/usr/bin/env bash
set -euo pipefail

# Builds a distributable Kota.app and wraps it in a DMG. The app is a universal binary (arm64 +
# x86_64) so it runs on both Apple Silicon and Intel Macs; the DMG is the only output. This script does
# NOT push anything to GitHub.
#
# Two modes:
#   - Ad hoc (default, no Apple Developer account): signs ad hoc, skips notarization and leaves Sparkle
#     updates off. Other Macs block its first launch until the person clicks Open Anyway in System
#     Settings > Privacy & Security (right-click > Open no longer does it since macOS 15).
#   - Developer ID: set CODESIGN_IDENTITY, SPARKLE_PUBLIC_KEY and the NOTARY_* creds. The app is signed
#     with the hardened runtime, notarized, stapled, and checks the appcast for updates. The appcast is
#     produced separately by Sparkle's generate_appcast (in release.yml).
#
# Required env:
#   KOTA_VERSION          human version, e.g. 0.1.0 (CFBundleShortVersionString)
# Optional env:
#   CODESIGN_IDENTITY     Developer ID Application identity (name or hash). Default: "-" (ad hoc).
#   SPARKLE_PUBLIC_KEY    base64 EdDSA public key -> baked into Info.plist (SUPublicEDKey). Without it the
#                         app ships no SUFeedURL, so Sparkle stays off. generate_appcast only signs the
#                         DMG if this matches the private key it signs with.
#   KOTA_BUILD       CFBundleVersion (monotonic). Default: script/build_number.sh for v$KOTA_VERSION
#                         (the commit count, suffixed when an earlier release tag shipped this commit).
#   FEED_URL              appcast URL baked into the app. Default: GitHub Pages project URL.
#   NOTARY_APPLE_ID / NOTARY_APP_PASSWORD / NOTARY_TEAM_ID   Apple ID, app-specific password, and team
#                         ID for notarytool. When all three are set, the app and DMG are notarized + stapled.
#   ALLOW_UNNOTARIZED=1   Skip notarization for a Developer ID dry run. Without it, a Developer ID build
#                         with missing notary creds is a hard error so CI never publishes an
#                         un-notarized build. Ad hoc builds are never notarized.

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

: "${KOTA_VERSION:?set KOTA_VERSION, e.g. 0.1.0}"
CODESIGN_IDENTITY="${CODESIGN_IDENTITY:--}"
SPARKLE_PUBLIC_KEY="${SPARKLE_PUBLIC_KEY:-}"

# Ad hoc signatures carry no team and no secure timestamp, and the hardened runtime's library
# validation would refuse the ad hoc-signed Sparkle framework, so ad hoc builds sign plainly.
if [ "$CODESIGN_IDENTITY" = "-" ]; then
  ADHOC=1
  SIGN_FLAGS=""
else
  ADHOC=0
  SIGN_FLAGS="--options runtime --timestamp"
fi

APP_NAME="Kota"
BUNDLE_ID="io.github.guilhermecanto.kota"
MIN_SYSTEM_VERSION="15.0"
VERSION="$KOTA_VERSION"
# CFBundleShortVersionString carries the full version, including any pre-release suffix (e.g.
# "0.7.0-beta.1"). This is the human-readable string Sparkle shows in its update prompt and the app
# shows in its footer/About, so they always match. Sparkle compares builds by CFBundleVersion (the
# monotonic build number below), not this string, and Developer ID notarization does not require it to
# be numeric. (Sparkle's own docs use a beta short version, e.g. "2.0b1".)
BUILD="${KOTA_BUILD:-$("$ROOT_DIR/script/build_number.sh" "v$VERSION")}"
FEED_URL="${FEED_URL:-https://guilhermecanto.github.io/kota/appcast.xml}"
DMG_NAME="$APP_NAME-$VERSION.dmg"

DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
APP_CONTENTS="$APP_BUNDLE/Contents"
APP_MACOS="$APP_CONTENTS/MacOS"
APP_HELPERS="$APP_CONTENTS/Helpers"
APP_RESOURCES="$APP_CONTENTS/Resources"
APP_BINARY="$APP_MACOS/$APP_NAME"
CLI_BINARY="$APP_HELPERS/kota"
DMG_PATH="$DIST_DIR/$DMG_NAME"
# dSYMs for symbolicating crash logs. A folder, since
# `dsym upload --directory` and Sparkle both want a directory of bundles, not a single path.
DSYM_DIR="$DIST_DIR/dSYMs"
APP_DSYM="$DSYM_DIR/$APP_NAME.app.dSYM"

# Decide notarization up front. CI always supplies the notarization login; a local dry run can
# opt out with ALLOW_UNNOTARIZED=1 (the build will then be Gatekeeper-blocked on other Macs). Missing
# creds without that opt-out is a hard error so CI never publishes an un-notarized DMG.
NOTARIZE=0
if [ "$ADHOC" = "1" ]; then
  echo "NOTE: ad hoc build — not notarized. Other Macs allow it in Privacy & Security > Open Anyway." >&2
elif [ -n "${NOTARY_APPLE_ID:-}" ] && [ -n "${NOTARY_APP_PASSWORD:-}" ] && [ -n "${NOTARY_TEAM_ID:-}" ]; then
  NOTARIZE=1
elif [ "${ALLOW_UNNOTARIZED:-}" = "1" ]; then
  echo "WARNING: ALLOW_UNNOTARIZED=1 — build will NOT be notarized (other Macs will block it)." >&2
else
  echo "Notarization creds missing (NOTARY_APPLE_ID / NOTARY_APP_PASSWORD / NOTARY_TEAM_ID)." >&2
  echo "Set them, or set ALLOW_UNNOTARIZED=1 for a local dry run." >&2
  exit 1
fi

notarize() {  # $1: artifact to submit (.zip or .dmg)
  xcrun notarytool submit "$1" \
    --apple-id "$NOTARY_APPLE_ID" --password "$NOTARY_APP_PASSWORD" --team-id "$NOTARY_TEAM_ID" --wait
}

echo "==> building $APP_NAME $VERSION ($BUILD) — universal (arm64 + x86_64)"
# Build each arch slice on its own and lipo them together. A multi-arch `swift build` needs Xcode's
# build system; one arch at a time works with the Command Line Tools alone. The *.bundle resources are
# the same for both slices, so they are copied from the arm64 build.
# `-Xswiftc -g` emits DWARF so `dsymutil` can build a real (line-level) dSYM for crash symbolication.
# This does NOT grow the shipped binary: Mach-O keeps DWARF in the .o files (referenced by the binary's
# debug map) and dsymutil extracts it into the .dSYM — the executable only carries the symbol table.
for arch in arm64 x86_64; do
  swift build -c release --arch "$arch" -Xswiftc -g --product Kota
  swift build -c release --arch "$arch" -Xswiftc -g --product kota-cli
done
BUILD_DIR="$(swift build -c release --arch arm64 -Xswiftc -g --show-bin-path)"
X86_BUILD_DIR="$(swift build -c release --arch x86_64 -Xswiftc -g --show-bin-path)"
for product in "$APP_NAME" kota-cli; do
  [ -x "$BUILD_DIR/$product" ] || { echo "missing built binary: $BUILD_DIR/$product" >&2; exit 1; }
  [ -x "$X86_BUILD_DIR/$product" ] || { echo "missing built binary: $X86_BUILD_DIR/$product" >&2; exit 1; }
done

echo "==> staging $APP_BUNDLE"
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_MACOS" "$APP_HELPERS" "$APP_RESOURCES"
lipo -create "$BUILD_DIR/$APP_NAME" "$X86_BUILD_DIR/$APP_NAME" -output "$APP_BINARY"
lipo -create "$BUILD_DIR/kota-cli" "$X86_BUILD_DIR/kota-cli" -output "$CLI_BINARY"
chmod +x "$APP_BINARY"
chmod +x "$CLI_BINARY"
# The shared module links Sparkle even though the one-shot CLI never initializes the updater. Helpers
# sit one directory below Contents, so give dyld the same embedded-framework location as the app binary.
install_name_tool -add_rpath "@executable_path/../Frameworks" "$CLI_BINARY"
# Fail loudly if the build ever silently regresses to a single arch (e.g. a dropped --arch flag): a
# fat binary is the whole point, and generate_appcast derives Sparkle's hardwareRequirements from it.
lipo -archs "$APP_BINARY" | grep -q "x86_64" && lipo -archs "$APP_BINARY" | grep -q "arm64" \
  || { echo "Expected a universal (arm64 + x86_64) binary, got: $(lipo -archs "$APP_BINARY")" >&2; exit 1; }
lipo -archs "$CLI_BINARY" | grep -q "x86_64" && lipo -archs "$CLI_BINARY" | grep -q "arm64" \
  || { echo "Expected a universal CLI, got: $(lipo -archs "$CLI_BINARY")" >&2; exit 1; }

# SwiftPM stamps LC_BUILD_VERSION's `sdk` field with the deployment target (macOS 15), not the real
# SDK it compiled against. macOS gates the modern Liquid Glass control appearance (pop-up buttons,
# pickers, etc.) on the linked SDK — a "15.0" stamp makes AppKit fall back to legacy Aqua controls.
# Restamp the sdk to 26.0 (Tahoe) while keeping minos at MIN_SYSTEM_VERSION so the app still runs on
# macOS 15 but gets the modern controls. Stamps every slice of the universal binary; re-signed below.
echo "==> stamping linked SDK 26.0 for Liquid Glass controls (minos stays $MIN_SYSTEM_VERSION)"
vtool -set-build-version macos "$MIN_SYSTEM_VERSION" 26.0 -replace -output "$APP_BINARY.tmp" "$APP_BINARY"
mv "$APP_BINARY.tmp" "$APP_BINARY"
chmod +x "$APP_BINARY"
# Fail loudly if any slice still reports the old SDK (a silent vtool no-op would ship legacy controls).
if vtool -show-build "$APP_BINARY" | grep -q "sdk 15.0"; then
  echo "SDK restamp failed: $APP_BINARY still reports sdk 15.0" >&2
  exit 1
fi

# Generate the dSYM for crash symbolication AFTER the vtool restamp, from the exact binary we ship, so
# the dSYM's Mach-O UUID matches the shipped one. (Verified: `vtool -set-build-version` rewrites only
# the build-version load command and preserves LC_UUID, so the restamp does not break symbol upload.)
# dsymutil follows the binary's debug map to the .build/*.o files (still present in this same build) to
# pull DWARF; signing happens later and never touches the UUID, so dSYM↔binary stay matched.
echo "==> generating dSYM (crash symbolication)"
rm -rf "$DSYM_DIR"
mkdir -p "$DSYM_DIR"
dsymutil "$APP_BINARY" -o "$APP_DSYM"
# Guard the symbolication contract: every arch UUID in the shipped binary must be present in the dSYM,
# else uploaded symbols would never match a crash report (a silent miss that looks like "no symbols").
for uuid in $(dwarfdump --uuid "$APP_BINARY" | awk '{print $2}'); do
  dwarfdump --uuid "$APP_DSYM" | grep -q "$uuid" \
    || { echo "dSYM UUID mismatch: $uuid (binary) absent from $APP_DSYM — symbolication would fail." >&2; exit 1; }
done
echo "    dSYM: $APP_DSYM"

shopt -s nullglob
for bundle in "$BUILD_DIR"/*.bundle; do
  cp -R "$bundle" "$APP_RESOURCES/$(basename "$bundle")"
done
shopt -u nullglob

# Install the app icon, drawn by assets/icon/render_icon.swift and compiled by script/compile_icon.sh.
echo "==> installing app icon"
cp "$ROOT_DIR/assets/AppIcon.prebuilt/AppIcon.icns" "$APP_RESOURCES/AppIcon.icns"

# Sparkle starts only when the bundle declares SUFeedURL (see UpdaterController), so a build without a
# public key leaves these keys out and the app never checks for updates.
SPARKLE_KEYS=""
if [ -n "$SPARKLE_PUBLIC_KEY" ]; then
  SPARKLE_KEYS="  <key>SUFeedURL</key><string>$FEED_URL</string>
  <key>SUPublicEDKey</key><string>$SPARKLE_PUBLIC_KEY</string>
  <key>SUEnableAutomaticChecks</key><true/>
  <key>SUScheduledCheckInterval</key><integer>3600</integer>"
else
  echo "NOTE: no SPARKLE_PUBLIC_KEY — automatic updates are off in this build." >&2
fi

cat >"$APP_CONTENTS/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key><string>$APP_NAME</string>
  <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
  <key>CFBundleName</key><string>$APP_NAME</string>
  <key>CFBundleDisplayName</key><string>$APP_NAME</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$BUILD</string>
  <key>LSMinimumSystemVersion</key><string>$MIN_SYSTEM_VERSION</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>LSUIElement</key><true/>
  <key>NSPrincipalClass</key><string>NSApplication</string>
  <key>NSHighResolutionCapable</key><true/>
$SPARKLE_KEYS
  <key>NSAppTransportSecurity</key>
  <dict>
    <key>NSExceptionDomains</key>
    <dict>
      <key>ts.net</key>
      <dict>
        <key>NSIncludesSubdomains</key><true/>
        <key>NSExceptionAllowsInsecureHTTPLoads</key><true/>
      </dict>
    </dict>
  </dict>
</dict>
</plist>
PLIST

# Embed + sign Sparkle (Developer ID: hardened runtime, secure timestamp; ad hoc: plain).
"$ROOT_DIR/script/embed_sparkle.sh" "$APP_BUNDLE" "$APP_BINARY" "$CODESIGN_IDENTITY" "$SIGN_FLAGS"

echo "==> signing app ($([ "$ADHOC" = "1" ] && echo "ad hoc" || echo "Developer ID, hardened runtime"))"
# shellcheck disable=SC2086 # SIGN_FLAGS is a list of flags
codesign --force $SIGN_FLAGS --sign "$CODESIGN_IDENTITY" "$CLI_BINARY"
# Not --deep: the Sparkle framework is signed above and must keep that signature. No get-task-allow
# entitlement (that debug flag would fail notarization); a non-sandboxed app needs no entitlements.
# shellcheck disable=SC2086
codesign --force $SIGN_FLAGS --sign "$CODESIGN_IDENTITY" "$APP_BUNDLE"
codesign --verify --deep --strict --verbose=2 "$APP_BUNDLE"

# Notarize + staple the app itself (not just the DMG) so it launches cleanly even offline after a
# Sparkle update extracts it from the disk image.
if [ "$NOTARIZE" = "1" ]; then
  echo "==> notarizing app (this can take a few minutes)"
  APP_ZIP="$DIST_DIR/$APP_NAME-notarize.zip"
  ditto -c -k --keepParent "$APP_BUNDLE" "$APP_ZIP"
  notarize "$APP_ZIP"
  xcrun stapler staple "$APP_BUNDLE"
  rm -f "$APP_ZIP"
fi

echo "==> building $DMG_PATH"
# The installer window: Kota on the left, Applications inside an open ring on the right, over the
# background drawn by assets/dmg/render_background.swift (script/compile_dmg_background.sh). The
# positions below match the icon centers in that script. Finder writes the layout into the volume's
# .DS_Store, so the image is built read-write, styled through Finder, then compressed. The first run
# asks to let the terminal control Finder.
VOLUME_DIR="/Volumes/$APP_NAME"
if [ -e "$VOLUME_DIR" ]; then
  echo "$VOLUME_DIR is already mounted; eject it first so Finder styles the right disk." >&2
  exit 1
fi
STAGE="$(mktemp -d)"
cp -R "$APP_BUNDLE" "$STAGE/$APP_NAME.app"
ln -s /Applications "$STAGE/Applications"
mkdir "$STAGE/.background"
cp "$ROOT_DIR/assets/dmg/background.tiff" "$STAGE/.background/background.tiff"
RW_DMG="$DIST_DIR/$APP_NAME-rw.dmg"
rm -f "$RW_DMG" "$DMG_PATH"
hdiutil create -volname "$APP_NAME" -srcfolder "$STAGE" -ov -fs HFS+ -format UDRW "$RW_DMG" >/dev/null
rm -rf "$STAGE"
hdiutil attach -readwrite -noverify -noautoopen "$RW_DMG" >/dev/null
SetFile -a V "$VOLUME_DIR/.background"

# Window bounds are {left, top, right, bottom}; the extra 28pt in height is the title bar, so the
# content area is exactly the 650x380 background.
osascript <<APPLESCRIPT
tell application "Finder"
  tell disk "$APP_NAME"
    open
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    set the bounds of container window to {200, 120, 850, 528}
    set viewOptions to the icon view options of container window
    set arrangement of viewOptions to not arranged
    set icon size of viewOptions to 128
    set text size of viewOptions to 13
    set background picture of viewOptions to file ".background:background.tiff"
    set position of item "$APP_NAME.app" of container window to {124, 174}
    set position of item "Applications" of container window to {442, 174}
    close
    open
    update without registering applications
    delay 1
    close
  end tell
end tell
APPLESCRIPT

# Give the disk Kota's icon. This comes after the Finder step, which drops an existing volume icon.
cp "$ROOT_DIR/assets/AppIcon.prebuilt/AppIcon.icns" "$VOLUME_DIR/.VolumeIcon.icns"
SetFile -a V "$VOLUME_DIR/.VolumeIcon.icns"
SetFile -a C "$VOLUME_DIR"
rm -rf "$VOLUME_DIR/.fseventsd"
sync
for attempt in 1 2 3 4 5; do
  hdiutil detach "$VOLUME_DIR" >/dev/null 2>&1 && break
  [ "$attempt" = "5" ] && { echo "Could not eject $VOLUME_DIR" >&2; exit 1; }
  sleep 2
done
hdiutil convert "$RW_DMG" -format UDZO -imagekey zlib-level=9 -o "$DMG_PATH" >/dev/null
rm -f "$RW_DMG"
if [ "$ADHOC" = "0" ]; then
  codesign --force --timestamp --sign "$CODESIGN_IDENTITY" "$DMG_PATH"
fi

# Notarize + staple the DMG too, so the first manual download isn't Gatekeeper-blocked.
if [ "$NOTARIZE" = "1" ]; then
  echo "==> notarizing dmg"
  notarize "$DMG_PATH"
  xcrun stapler staple "$DMG_PATH"
  echo "==> notarized + stapled"
fi

# The same DMG under a fixed name, uploaded beside the versioned one so
# https://github.com/GuilhermeCanto/kota/releases/latest/download/Kota.dmg always serves the newest.
cp "$DMG_PATH" "$DIST_DIR/$APP_NAME.dmg"

echo "==> done"
echo "    DMG:  $DMG_PATH (also $DIST_DIR/$APP_NAME.dmg)"
echo "    dSYM: $APP_DSYM."
if [ -n "$SPARKLE_PUBLIC_KEY" ]; then
  echo "    The appcast is generated from this DMG by generate_appcast (see release.yml)."
fi
