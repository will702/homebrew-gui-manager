#!/usr/bin/env bash
# Create a compressed UDZO DMG from dist/HomebrewManager.app
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST="${DIST_DIR:-$ROOT/dist}"
APP="${APP_PATH:-$DIST/HomebrewManager.app}"
VOLUME_NAME="${DMG_VOLUME_NAME:-Homebrew Manager}"
VERSION="${MARKETING_VERSION:-}"
OUTPUT="${DMG_PATH:-}"

if [[ -z "$OUTPUT" ]]; then
  if [[ -n "$VERSION" ]]; then
    OUTPUT="$DIST/HomebrewManager-${VERSION}.dmg"
  else
    OUTPUT="$DIST/HomebrewManager.dmg"
  fi
fi

if [[ ! -d "$APP" ]]; then
  echo "error: app not found at $APP" >&2
  exit 1
fi

mkdir -p "$DIST"
STAGE="$(mktemp -d "${TMPDIR:-/tmp}/hm-dmg.XXXXXX")"
cleanup() { rm -rf "$STAGE"; }
trap cleanup EXIT

echo "==> Staging DMG contents"
# Finder-friendly display name on the volume
ditto "$APP" "$STAGE/Homebrew Manager.app"
ln -s /Applications "$STAGE/Applications"

# Optional volume icon (icns copied as .VolumeIcon.icns)
ICNS="$ROOT/Resources/Brand/AppIcon.icns"
if [[ -f "$ICNS" ]]; then
  cp "$ICNS" "$STAGE/.VolumeIcon.icns"
fi

# Hide symbolic clutter from casual browsing where possible
if [[ -f "$STAGE/.VolumeIcon.icns" ]]; then
  # Set custom icon bit on the volume later after attach if needed; file presence is enough for many cases
  true
fi

echo "==> Creating DMG: $OUTPUT"
rm -f "$OUTPUT"
hdiutil create \
  -volname "$VOLUME_NAME" \
  -srcfolder "$STAGE" \
  -ov \
  -format UDZO \
  -imagekey zlib-level=9 \
  "$OUTPUT"

# Also keep a stable unversioned name for CI artifacts
if [[ "$(basename "$OUTPUT")" != "HomebrewManager.dmg" ]]; then
  cp "$OUTPUT" "$DIST/HomebrewManager.dmg"
fi

echo "==> DMG ready"
ls -lh "$OUTPUT"
hdiutil verify "$OUTPUT" >/dev/null && echo "    verify: OK"
