#!/usr/bin/env bash
set -euo pipefail

VERSION="${1:-}"
if [[ ! "$VERSION" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "Usage: ./Scripts/release.sh vX.Y.Z (e.g. ./Scripts/release.sh v1.1.0)" >&2
    exit 1
fi

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
REPO_DIR="$(cd "$ROOT_DIR/.." && pwd)"
REPO="Oleg-Iakushev/dictor"
DMG_PATH="$ROOT_DIR/build/Dictor-${VERSION}-macOS-arm64.dmg"
APPCAST_PATH="$ROOT_DIR/build/appcast.xml"
CHECKSUMS_PATH="$ROOT_DIR/build/SHA256SUMS.txt"

echo "=== [1/5] Pre-flight checks ==="
cd "$REPO_DIR"

BRANCH="$(git rev-parse --abbrev-ref HEAD)"
if [ "$BRANCH" != "main" ]; then
    echo "ERROR: Must release from 'main' branch (current: $BRANCH)" >&2
    exit 1
fi

if ! git diff-index --quiet HEAD --; then
    echo "ERROR: Working tree has uncommitted changes. Commit and push first." >&2
    exit 1
fi

git fetch origin main --quiet
LOCAL_HEAD="$(git rev-parse HEAD)"
REMOTE_HEAD="$(git rev-parse origin/main)"
if [ "$LOCAL_HEAD" != "$REMOTE_HEAD" ]; then
    echo "ERROR: Local main ($LOCAL_HEAD) != origin/main ($REMOTE_HEAD). Push or pull first." >&2
    exit 1
fi

if ! command -v gh >/dev/null 2>&1; then
    echo "ERROR: GitHub CLI (gh) is required. Install with: brew install gh" >&2
    exit 1
fi

if ! gh auth status >/dev/null 2>&1; then
    echo "ERROR: GitHub CLI is not authenticated. Run: gh auth login" >&2
    exit 1
fi

echo "=== [2/5] Running DictorTests ==="
cd "$ROOT_DIR"
swift run DictorTests

echo "=== [3/5] Building & packaging $VERSION ==="
"$ROOT_DIR/Scripts/package-dmg.sh" "$VERSION"

echo "=== [4/5] Signing Sparkle appcast & computing SHA-256 ==="
"$ROOT_DIR/Scripts/generate-appcast.sh" "$VERSION" "$DMG_PATH" "$APPCAST_PATH"
(
    cd "$ROOT_DIR/build"
    shasum -a 256 "$(basename "$DMG_PATH")" "$(basename "$APPCAST_PATH")" > "$CHECKSUMS_PATH"
)
cat "$CHECKSUMS_PATH"

echo "=== [5/5] Tagging & publishing GitHub Release $VERSION ==="
cd "$REPO_DIR"
if git rev-parse -q --verify "refs/tags/$VERSION" >/dev/null; then
    TAG_COMMIT="$(git rev-list -n 1 "$VERSION")"
    if [ "$TAG_COMMIT" != "$LOCAL_HEAD" ]; then
        git tag -f -a "$VERSION" -m "Dictor $VERSION"
        git push -f origin "$VERSION"
    else
        git push origin "$VERSION"
    fi
else
    git tag -a "$VERSION" -m "Dictor $VERSION"
    git push origin "$VERSION"
fi

if gh release view "$VERSION" --repo "$REPO" >/dev/null 2>&1; then
    gh release upload "$VERSION" \
        "$DMG_PATH" \
        "$APPCAST_PATH" \
        "$CHECKSUMS_PATH" \
        --repo "$REPO" \
        --clobber
else
    gh release create "$VERSION" \
        "$DMG_PATH" \
        "$APPCAST_PATH" \
        "$CHECKSUMS_PATH" \
        --repo "$REPO" \
        --title "Dictor $VERSION" \
        --generate-notes
fi

echo "=== Live verification ==="
LIVE_APPCAST="$(curl -fsSL "https://github.com/${REPO}/releases/latest/download/appcast.xml")"
echo "$LIVE_APPCAST"
SHORT_VERSION="${VERSION#v}"
if ! printf '%s' "$LIVE_APPCAST" | grep -q "<sparkle:version>${SHORT_VERSION}</sparkle:version>"; then
    echo "ERROR: Live appcast.xml does not match expected version $SHORT_VERSION" >&2
    exit 1
fi

echo "RELEASE $VERSION PUBLISHED AND VERIFIED LIVE!"
