#!/usr/bin/env bash
# Update Casks/homebrew-manager.rb with a new version + sha256 from a DMG.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CASK="$ROOT/Casks/homebrew-manager.rb"
VERSION="${1:-}"
DMG="${2:-}"

if [[ -z "$VERSION" || -z "$DMG" ]]; then
  echo "usage: $0 <version> <path-to-dmg>" >&2
  exit 1
fi
if [[ ! -f "$DMG" ]]; then
  echo "error: DMG not found: $DMG" >&2
  exit 1
fi
if [[ ! -f "$CASK" ]]; then
  echo "error: cask not found: $CASK" >&2
  exit 1
fi

SHA="$(shasum -a 256 "$DMG" | awk '{print $1}')"
echo "version=$VERSION"
echo "sha256=$SHA"
echo "dmg=$DMG"

# Portable in-place edit
tmp="$(mktemp)"
awk -v ver="$VERSION" -v sha="$SHA" '
  /^  version "/ { print "  version \"" ver "\""; next }
  /^  sha256 "/ { print "  sha256 \"" sha "\""; next }
  { print }
' "$CASK" > "$tmp"
mv "$tmp" "$CASK"

echo "Updated $CASK"
grep -E '^\s+(version|sha256) ' "$CASK"
