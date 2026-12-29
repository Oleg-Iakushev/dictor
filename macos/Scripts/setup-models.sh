#!/usr/bin/env bash
set -euo pipefail

MODELS_DIR="${1:-$HOME/Library/Application Support/Dictor/models}"
BASE_URL="https://huggingface.co/TelegramMessenger/TinyASR/resolve/main/models"

mkdir -p "$MODELS_DIR"

download_and_unpack() {
    local name="$1"
    local target="$MODELS_DIR/$name"
    local gz="$target.gz"

    if [ -s "$target" ]; then
        echo "Already exists: $target"
        return 0
    fi

    echo "Downloading $name.gz..."
    curl -fL --retry 3 --progress-bar "$BASE_URL/$name.gz" -o "$gz"
    echo "Unpacking $name..."
    gunzip -f "$gz"
    test -s "$target"
}

download_and_unpack "en-ru-uk.tzf"
download_and_unpack "silero_vad.onnx"
download_and_unpack "tinypar.tpar"

ls -lh "$MODELS_DIR"
