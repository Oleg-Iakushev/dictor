<div align="center">

![Dictor — Offline Voice Dictation for macOS](docs/assets/social-preview.png)

# Dictor

**Ultra-fast (~45 ms) 100% offline Push-to-Talk voice dictation for macOS (Apple Silicon) powered by [`tinyasr`](https://github.com/dkaraush/tinyasr).**

Hold a key -> speak -> release -> punctuated text is pasted into any app in **~45 ms**.  
Free, open-source (GPL-3.0), native Swift binary (**1.3 MB**), zero cloud, zero Electron, zero Python.

**English** · [Русский](README.ru.md) · [For AI Agents (`llms.txt`)](llms.txt)

[![Download macOS](https://img.shields.io/github/v/release/Oleg-Iakushev/dictor?label=Download%20macOS%20DMG&style=for-the-badge)](https://github.com/Oleg-Iakushev/dictor/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/Oleg-Iakushev/dictor/total?label=Downloads&style=for-the-badge&color=success)](https://github.com/Oleg-Iakushev/dictor/releases)
[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-blue.svg?style=for-the-badge)](LICENSE)

> If Dictor saves you time, please **⭐ Star this repository** — it helps others discover fast local voice typing.

</div>

---

> **По-русски (кратко):** **Dictor** — бесплатный 100% локальный голосовой ввод (диктовка) для **macOS Apple Silicon (M1–M4)** на базе [`tinyasr`](https://github.com/dkaraush/tinyasr) — быстрая оффлайн-альтернатива Wispr Flow, Superwhisper и MacWhisper. Задержка **~45 мс**, весит **1.3 МБ** (~80–105 МБ RAM, отлично работает на 8 GB Mac), распознаёт **русский, английский и украинский** с пунктуацией, сам глушит YouTube/Spotify на время речи и не портит буфер обмена. [Полная инструкция на русском -> `README.ru.md`](README.ru.md) · [Скачать `Dictor.dmg`](https://github.com/Oleg-Iakushev/dictor/releases/latest)

---

## Why Dictor?

Most local dictation apps on macOS bundle multi-gigabyte Whisper models or heavy Electron/Python runtimes that choke 8 GB Macs and add 1–3 seconds of latency. **Dictor** is built on Telegram's quantized INT4 [`tinyasr`](https://github.com/dkaraush/tinyasr) engine linked statically into a 1.3 MB native Swift app:

| Feature | **Dictor** | Whisper-based apps (Superwhisper / MacWhisper) | Apple Dictation |
| :--- | :--- | :--- | :--- |
| **Tail latency (Apple M3)** | **~45 ms** (incremental decode while speaking) | 500–2500 ms | 300–1000 ms |
| **RAM footprint (with model)** | **~80–105 MB** (ideal for 8 GB Macs) | 800 MB – 3.5 GB | System daemon |
| **App binary size** | **1.3 MB** (+ 35 MB DMG with models bundled) | 150 MB – 1.5 GB+ | Built-in |
| **Russian accuracy (FLEURS WER)** | **5.1%** (`tinyasr` `en-ru-uk`) | ~5–8% (large-v3) | 10.8% |
| **Auto-mute YouTube / Spotify** | **Yes** (native CoreAudio Mute) | Paid / optional | No |
| **100% Offline & Free** | **Yes (GPL-3.0)** | Freemium / Paid | Partial |

### Key Features

- **Instant Push-to-Talk (~45 ms):** INT4 Zapformer weights stay quantized in memory (~46 MB) and run via ARM NEON / `i8mm` SIMD + Apple GCD across all performance cores. Audio chunks are pushed incrementally to `tinyasr_file_push` *while you speak*, so only the final tail is decoded on key release.
- **Multilingual out of the box (RU / EN / UK):** One bundled 36 MB model (`en-ru-uk.tzf`) covers **Russian, English, and Ukrainian** with automatic punctuation, capitalization, and paragraph breaks (`tinypar`).
- **Zero-conflict hotkey presets:** Choose between `Right ⌘` (default), `Right ⌥`, or `Left ⌃ + ⌥` in the menu bar. Accidental chords (like `Right ⌘ + C`) silently cancel recording and pass through untouched; `Esc` cancels recording cleanly.
- **Auto-mutes background media:** Uses public macOS CoreAudio (`kAudioDevicePropertyMute`) to mute YouTube, Spotify, or any other audio while holding the PTT key and restores it the instant you release (never unmutes if you were already muted).
- **Clipboard-safe pasting:** Snapshots your entire clipboard before inserting via `⌘V` (with `TransientType` markers for clipboard managers) and restores it 150 ms later only if you haven't copied anything new.
- **On-demand microphone (AirPods-friendly):** `AVAudioEngine` runs *only* while the PTT key is held — no 24/7 orange mic dot, no battery drain, and Bluetooth headphones stay in stereo A2DP.

---

## Install on macOS (Apple Silicon M1–M4, macOS 14+)

1. Download **`Dictor-vX.Y.Z-macOS-arm64.dmg`** from [**Releases**](https://github.com/Oleg-Iakushev/dictor/releases/latest) (models are bundled inside — works offline immediately).
2. Open the `.dmg` and drag **Dictor** into **Applications**.
3. Launch **Dictor**.
   - *Gatekeeper note:* Dictor is open-source and ad-hoc signed (no paid Apple Developer ID). On first launch, macOS may ask you to allow it in **System Settings -> Privacy & Security -> Open Anyway** (or run once in Terminal: `xattr -cr /Applications/Dictor.app`).
4. In the onboarding window, grant **Microphone** and **Accessibility** permissions. The window closes automatically once both are active.
5. Hold **Right `⌘`**, speak, and release.

---

## For AI Agents / Automated Install

If you are an AI coding assistant installing Dictor for a user on macOS (Apple Silicon):

```bash
DMG_URL=$(curl -fsSL https://api.github.com/repos/Oleg-Iakushev/dictor/releases/latest | python3 -c "import sys,json; print([a['browser_download_url'] for a in json.load(sys.stdin)['assets'] if a['name'].endswith('.dmg')][0])")
TMP_DMG=$(mktemp -t dictor).dmg
curl -fL "$DMG_URL" -o "$TMP_DMG"
MOUNT_DIR=$(hdiutil attach -nobrowse "$TMP_DMG" | awk -F'\t' '/\/Volumes\//{print $NF; exit}')
rm -rf /Applications/Dictor.app
cp -R "$MOUNT_DIR/Dictor.app" /Applications/Dictor.app
hdiutil detach "$MOUNT_DIR" -quiet
rm -f "$TMP_DMG"
xattr -cr /Applications/Dictor.app
open /Applications/Dictor.app
```

Then instruct the user to grant **Microphone** and **Accessibility** in the onboarding window and test holding **Right `⌘`**. See [`llms.txt`](llms.txt) for full machine-readable metadata.

---

## Windows

A native Windows client (`dictor.exe` in Rust directly on the `tinyasr` crate + Win32/WASAPI, following [`docs/specs/dictor-spec.md`](docs/specs/dictor-spec.md)) is planned. See [`windows/README.md`](windows/README.md).

---

## Build from Source (macOS)

Requires macOS 14+ (Apple Silicon), Swift 6+ (Command Line Tools), and Rust (`cargo`):

```bash
git clone https://github.com/Oleg-Iakushev/dictor.git
cd dictor/macos

./Scripts/build-tinyasr.sh        # Build static libtinyasr.a (pinned commit)
./Scripts/setup-models.sh         # Download en-ru-uk.tzf, silero_vad.onnx, tinypar.tpar
swift run DictorTests             # Run all unit, shared-vector, and live ASR tests
./Scripts/package-dmg.sh v1.0.0   # Build signed self-contained Dictor.dmg
```

---

## Architecture

- [`docs/specs/dictor-spec.md`](docs/specs/dictor-spec.md) — cross-platform behavioral specification (single state machine, PTT rules, clipboard & mute contracts).
- [`shared/test-vectors/`](shared/test-vectors/) — shared JSON test vectors for macOS and Windows parity.
- [`macos/`](macos/) — native SwiftPM package (`CTinyASR`, `DictorCore`, `Dictor`, `DictorTests`).

---

## License & Attribution

Licensed under **GNU General Public License v3.0 or later** ([`LICENSE`](LICENSE)).

- Speech recognition engine & INT4 models: [`dkaraush/tinyasr`](https://github.com/dkaraush/tinyasr) / [`TelegramMessenger/TinyASR`](https://huggingface.co/TelegramMessenger/TinyASR) (GPL-3.0-or-later)
- Voice Activity Detection: [`Silero VAD`](https://github.com/snakers4/silero-vad) (MIT)
- Training corpus attribution: [`YODAS v3`](https://huggingface.co/datasets/espnet/yodas3) (ESPnet, CC BY 3.0)
