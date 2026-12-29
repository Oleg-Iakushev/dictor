#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
SRC_DIR="$ROOT_DIR/Vendor/tinyasr-src"
OUT_LIB="$ROOT_DIR/Vendor/libtinyasr.a"
OUT_HDR="$ROOT_DIR/Sources/CTinyASR/include/tinyasr.h"
TINYASR_SHA="8bdecc4d2bdd3eb53f3c7961372f8b102ea86dd0"

export PATH="$HOME/.cargo/bin:/opt/homebrew/bin:$PATH"

if ! command -v cargo >/dev/null 2>&1; then
    echo "cargo not found; install Rust via https://rustup.rs or 'brew install rust'" >&2
    exit 1
fi

mkdir -p "$ROOT_DIR/Vendor" "$ROOT_DIR/Sources/CTinyASR/include"

if [ ! -d "$SRC_DIR/.git" ]; then
    git clone https://github.com/dkaraush/tinyasr.git "$SRC_DIR"
fi

git -C "$SRC_DIR" fetch --all --tags
git -C "$SRC_DIR" checkout --force "$TINYASR_SHA"

echo "Building libtinyasr.a at $TINYASR_SHA (release, c-api)..."
(cd "$SRC_DIR" && cargo build --release --features c-api)

cp "$SRC_DIR/target/release/libtinyasr.a" "$OUT_LIB"
cp "$SRC_DIR/include/tinyasr.h" "$OUT_HDR"

echo "Built: $OUT_LIB"
lipo -info "$OUT_LIB"
