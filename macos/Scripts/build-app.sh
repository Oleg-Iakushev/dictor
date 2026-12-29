#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_DIR="$ROOT_DIR/build/Dictor.app"
BUNDLE_MODELS=0
MODELS_SRC="${MODELS_DIR:-$HOME/Library/Application Support/Dictor/models}"

for arg in "$@"; do
    case "$arg" in
        --bundle-models) BUNDLE_MODELS=1 ;;
    esac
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
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"

cp "$ROOT_DIR/.build/release/Dictor" "$APP_DIR/Contents/MacOS/Dictor"
cp "$ROOT_DIR/Resources/Info.plist" "$APP_DIR/Contents/Info.plist"
cp "$ROOT_DIR/Resources/Dictor.icns" "$APP_DIR/Contents/Resources/Dictor.icns"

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
codesign --verify --verbose "$APP_DIR"

echo "Built and signed: $APP_DIR"
du -sh "$APP_DIR"
