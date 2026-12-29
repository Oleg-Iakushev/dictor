#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
REPO_DIR="$(cd "$ROOT_DIR/.." && pwd)"
VERSION="${1:-v1.1.0}"
OUT_DMG="$ROOT_DIR/build/Dictor-${VERSION}-macOS-arm64.dmg"
STAGING="$(mktemp -d)"

trap 'rm -rf "$STAGING"' EXIT

"$ROOT_DIR/Scripts/build-app.sh" --bundle-models --version "$VERSION"

ditto "$ROOT_DIR/build/Dictor.app" "$STAGING/Dictor.app"
ln -s /Applications "$STAGING/Applications"
if [ -f "$REPO_DIR/LICENSE" ]; then
    cp "$REPO_DIR/LICENSE" "$STAGING/LICENSE.txt"
fi

rm -f "$OUT_DMG"
hdiutil create \
    -volname "Dictor" \
    -srcfolder "$STAGING" \
    -ov \
    -format UDZO \
    "$OUT_DMG"

echo "Packaged DMG: $OUT_DMG"
ls -lh "$OUT_DMG"
