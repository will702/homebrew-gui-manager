#!/usr/bin/env bash
# Build a Release .app, zip, and DMG ready for distribution / CI artifacts.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST="$ROOT/dist"
DERIVED="${DERIVED_DATA_PATH:-$ROOT/.derivedData}"
SCHEME="HomebrewManager"
WORKSPACE="$ROOT/HomebrewManager.xcworkspace"
CONFIG="${BUILD_CONFIGURATION:-Release}"
# CI often has no signing identity — allow override (default YES for local).
SIGNING_ALLOWED="${CODE_SIGNING_ALLOWED:-YES}"
MAKE_DMG="${MAKE_DMG:-YES}"

# Read marketing version from Shared.xcconfig when not provided
if [[ -z "${MARKETING_VERSION:-}" ]]; then
  MARKETING_VERSION="$(
    awk -F' = ' '/^MARKETING_VERSION / { print $2; exit }' "$ROOT/Config/Shared.xcconfig" \
      | tr -d '[:space:]'
  )"
fi
export MARKETING_VERSION

mkdir -p "$DIST"

echo "==> Cleaning previous Release products"
rm -rf "$DIST/HomebrewManager.app" "$DIST/HomebrewManager.zip" "$DIST"/HomebrewManager*.dmg "$DERIVED"

echo "==> Building $CONFIG (CODE_SIGNING_ALLOWED=$SIGNING_ALLOWED)"
xcodebuild \
  -workspace "$WORKSPACE" \
  -scheme "$SCHEME" \
  -configuration "$CONFIG" \
  -derivedDataPath "$DERIVED" \
  -destination "platform=macOS" \
  CODE_SIGNING_ALLOWED="$SIGNING_ALLOWED" \
  build

APP="$(find "$DERIVED/Build/Products/$CONFIG" -maxdepth 1 -name 'HomebrewManager.app' -print -quit)"
if [[ -z "$APP" || ! -d "$APP" ]]; then
  echo "error: HomebrewManager.app not found under $DERIVED/Build/Products/$CONFIG" >&2
  exit 1
fi

echo "==> Copying app to dist/"
ditto "$APP" "$DIST/HomebrewManager.app"

echo "==> Creating zip"
ditto -c -k --keepParent "$DIST/HomebrewManager.app" "$DIST/HomebrewManager.zip"
if [[ -n "$MARKETING_VERSION" ]]; then
  cp "$DIST/HomebrewManager.zip" "$DIST/HomebrewManager-${MARKETING_VERSION}.zip"
fi

echo "==> Verifying icon"
ICON_COUNT="$(find "$DIST/HomebrewManager.app/Contents/Resources" -name 'AppIcon*' 2>/dev/null | wc -l | tr -d ' ')"
echo "    AppIcon assets in bundle: ${ICON_COUNT:-0}"

echo "==> codesign check (informational)"
codesign -dv --verbose=2 "$DIST/HomebrewManager.app" 2>&1 | head -20 || true

if [[ "$MAKE_DMG" == "YES" ]]; then
  "$ROOT/Scripts/create-dmg.sh"
fi

cat <<EOF

Done.
  App:  $DIST/HomebrewManager.app
  Zip:  $DIST/HomebrewManager.zip
  DMG:  $DIST/HomebrewManager.dmg (and versioned copy if MARKETING_VERSION set)

Next (optional notarization with Developer ID):
  1. Export/sign with: CODE_SIGN_IDENTITY="Developer ID Application: …"
  2. xcrun notarytool submit dist/HomebrewManager.zip --keychain-profile <PROFILE> --wait
  3. xcrun stapler staple dist/HomebrewManager.app

Note: App Sandbox is disabled (required for brew). Not Mac App Store–ready.
EOF
