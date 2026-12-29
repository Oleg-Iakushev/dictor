#!/usr/bin/env bash
set -euo pipefail

VERSION_TAG="${1:?Usage: generate-appcast.sh <vX.Y.Z> <dmg-path> <out-appcast.xml>}"
DMG_PATH="${2:?Missing dmg path}"
OUT_PATH="${3:?Missing output appcast path}"
SPARKLE_VERSION="${SPARKLE_VERSION:-2.11.1}"
SPARKLE_ACCOUNT="${SPARKLE_ACCOUNT:-dictor}"
REPO="${GITHUB_REPOSITORY:-Oleg-Iakushev/dictor}"

SHORT_VERSION="${VERSION_TAG#v}"
DMG_NAME="$(basename "$DMG_PATH")"
DMG_LENGTH="$(wc -c < "$DMG_PATH" | tr -d ' ')"
PUB_DATE="$(LC_ALL=C date -u '+%a, %d %b %Y %H:%M:%S +0000')"

SIGN_UPDATE="${SPARKLE_SIGN_UPDATE:-}"
if [ -z "$SIGN_UPDATE" ] || [ ! -x "$SIGN_UPDATE" ]; then
    CACHE_DIR="$HOME/Library/Caches/Dictor/sparkle-${SPARKLE_VERSION}"
    SIGN_UPDATE="$CACHE_DIR/bin/sign_update"
    if [ ! -x "$SIGN_UPDATE" ]; then
        mkdir -p "$CACHE_DIR"
        TMP_TAR="$(mktemp)"
        trap 'rm -f "$TMP_TAR"' EXIT
        curl -fsSL "https://github.com/sparkle-project/Sparkle/releases/download/${SPARKLE_VERSION}/Sparkle-${SPARKLE_VERSION}.tar.xz" \
            -o "$TMP_TAR"
        tar -xf "$TMP_TAR" -C "$CACHE_DIR" ./bin/sign_update
        rm -f "$TMP_TAR"
        trap - EXIT
    fi
fi

if [ -n "${SPARKLE_PRIVATE_KEY:-}" ]; then
    SIGNATURE="$(printf '%s' "$SPARKLE_PRIVATE_KEY" | "$SIGN_UPDATE" --ed-key-file - -p "$DMG_PATH")"
else
    SIGNATURE="$("$SIGN_UPDATE" --account "$SPARKLE_ACCOUNT" -p "$DMG_PATH")"
    "$SIGN_UPDATE" --account "$SPARKLE_ACCOUNT" --verify "$DMG_PATH" "$SIGNATURE"
fi

if [ -z "$SIGNATURE" ]; then
    echo "ERROR: Failed to generate EdDSA signature" >&2
    exit 1
fi

mkdir -p "$(dirname "$OUT_PATH")"
cat > "$OUT_PATH" <<EOF
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle" xmlns:dc="http://purl.org/dc/elements/1.1/">
  <channel>
    <title>Dictor Updates</title>
    <link>https://github.com/${REPO}</link>
    <description>Dictor macOS releases</description>
    <language>ru</language>
    <item>
      <title>Dictor ${VERSION_TAG}</title>
      <pubDate>${PUB_DATE}</pubDate>
      <sparkle:version>${SHORT_VERSION}</sparkle:version>
      <sparkle:shortVersionString>${SHORT_VERSION}</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>14.0</sparkle:minimumSystemVersion>
      <link>https://github.com/${REPO}/releases/tag/${VERSION_TAG}</link>
      <enclosure
        url="https://github.com/${REPO}/releases/download/${VERSION_TAG}/${DMG_NAME}"
        length="${DMG_LENGTH}"
        type="application/octet-stream"
        sparkle:edSignature="${SIGNATURE}" />
    </item>
  </channel>
</rss>
EOF

echo "Generated & verified appcast: $OUT_PATH (version=$SHORT_VERSION, length=$DMG_LENGTH)"
