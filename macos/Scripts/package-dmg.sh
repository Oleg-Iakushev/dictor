#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="${1:-v1.0.0}"
OUT_DMG="$ROOT_DIR/build/Dictor-${VERSION}-macOS-arm64.dmg"
STAGING="$(mktemp -d)"

trap 'rm -rf "$STAGING"' EXIT

"$ROOT_DIR/Scripts/build-app.sh" --bundle-models

cp -R "$ROOT_DIR/build/Dictor.app" "$STAGING/Dictor.app"
ln -s /Applications "$STAGING/Applications"

rm -f "$OUT_DMG"
hdiutil create \
    -volname "Dictor" \
    -srcfolder "$STAGING" \
    -ov \
    -format UDZO \
    "$OUT_DMG"

echo "Packaged DMG: $OUT_DMG"
ls -lh "$OUT_DMG"
