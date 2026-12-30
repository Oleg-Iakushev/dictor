#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_DIR="$ROOT_DIR/build/Dictor.app"
BUNDLE_MODELS=0
APP_VERSION=""
MODELS_SRC="${MODELS_DIR:-$HOME/Library/Application Support/Dictor/models}"

while [ "$#" -gt 0 ]; do
    case "$1" in
        --bundle-models) BUNDLE_MODELS=1 ;;
        --version)
            shift
            APP_VERSION="${1:-}"
            ;;
    esac
    shift || true
done

cd "$ROOT_DIR"

if [ ! -f "$ROOT_DIR/Vendor/libtinyasr.a" ]; then
    "$ROOT_DIR/Scripts/build-tinyasr.sh"
fi

if [ ! -f "$ROOT_DIR/Resources/Dictor.icns" ]; then
    "$ROOT_DIR/Scripts/make-icon.sh"
fi

echo "Building Dictor (release)..."
swift build -c release --product Dictor

rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources" "$APP_DIR/Contents/Frameworks"

cp "$ROOT_DIR/.build/release/Dictor" "$APP_DIR/Contents/MacOS/Dictor"
cp "$ROOT_DIR/Resources/Info.plist" "$APP_DIR/Contents/Info.plist"
cp "$ROOT_DIR/Resources/Dictor.icns" "$APP_DIR/Contents/Resources/Dictor.icns"
for lproj in "$ROOT_DIR/Resources/"*.lproj; do
    if [ -d "$lproj" ]; then
        cp -R "$lproj" "$APP_DIR/Contents/Resources/"
    fi
done

# Stamp SemVer version into Info.plist if --version looks like vX.Y.Z or X.Y.Z
CLEAN_VERSION="${APP_VERSION#v}"
if [[ "$CLEAN_VERSION" =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?$ ]]; then
    /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $CLEAN_VERSION" "$APP_DIR/Contents/Info.plist"
    /usr/libexec/PlistBuddy -c "Set :CFBundleVersion $CLEAN_VERSION" "$APP_DIR/Contents/Info.plist"
fi

# Embed Sparkle.framework from SwiftPM artifacts
SPARKLE_FW="$(find "$ROOT_DIR/.build/artifacts" -path "*/Sparkle.xcframework/macos-*/Sparkle.framework" -type d 2>/dev/null | head -n 1)"
if [ -z "$SPARKLE_FW" ]; then
    echo "ERROR: Sparkle.framework not found in .build/artifacts" >&2
    exit 1
fi
ditto "$SPARKLE_FW" "$APP_DIR/Contents/Frameworks/Sparkle.framework"

if [ "$BUNDLE_MODELS" -eq 1 ]; then
    if [ ! -s "$MODELS_SRC/en-ru-uk.tzf" ] || [ ! -s "$MODELS_SRC/silero_vad.onnx" ]; then
        "$ROOT_DIR/Scripts/setup-models.sh" "$MODELS_SRC"
    fi
    mkdir -p "$APP_DIR/Contents/Resources/models"
    cp "$MODELS_SRC/en-ru-uk.tzf" "$APP_DIR/Contents/Resources/models/"
    cp "$MODELS_SRC/silero_vad.onnx" "$APP_DIR/Contents/Resources/models/"
    if [ -s "$MODELS_SRC/tinypar.tpar" ]; then
        cp "$MODELS_SRC/tinypar.tpar" "$APP_DIR/Contents/Resources/models/"
    fi
fi

codesign --force --deep --sign - "$APP_DIR"
codesign --verify --deep --strict --verbose "$APP_DIR"

echo "Built and signed: $APP_DIR"
du -sh "$APP_DIR"
