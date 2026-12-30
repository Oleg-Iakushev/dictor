<div align="center">

![Dictor — Offline Voice Dictation for macOS](docs/assets/social-preview.png)

# Dictor

**Hold `Right ⌘` → speak → release → punctuated text pasted into any app in ~45 ms.**  
100% offline Push-to-Talk voice dictation for macOS (Apple Silicon), powered by Telegram's [`tinyasr`](https://github.com/dkaraush/tinyasr).

**English** · [Русский](README.ru.md) · [For AI Agents (`llms.txt`)](llms.txt)

[![Download macOS DMG](https://img.shields.io/github/v/release/Oleg-Iakushev/dictor?label=Download%20macOS%20DMG&style=for-the-badge&color=0A84FF)](https://github.com/Oleg-Iakushev/dictor/releases/latest)
[![macOS 14+ Apple Silicon](https://img.shields.io/badge/macOS%2014%2B-Apple%20Silicon-111111?style=for-the-badge&logo=apple&logoColor=white)](https://github.com/Oleg-Iakushev/dictor/releases/latest)
[![GitHub Stars](https://img.shields.io/github/stars/Oleg-Iakushev/dictor?style=for-the-badge&color=F59E0B)](https://github.com/Oleg-Iakushev/dictor/stargazers)
[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-2EA043?style=for-the-badge)](LICENSE)

</div>

---

> **По-русски (кратко):** **Dictor** — бесплатный 100% локальный голосовой ввод для **macOS Apple Silicon (M1–M4)** на базе [`tinyasr`](https://github.com/dkaraush/tinyasr) — быстрая оффлайн-альтернатива Wispr Flow, Superwhisper и MacWhisper. Отклик **~45 мс**, бинарник **1.3 МБ** (~90 МБ RAM, идеально для 8 GB Mac), **русский / английский / украинский** с пунктуацией, авто-мьют YouTube/Spotify во время речи, 1-клик автообновления и русский/английский интерфейс. [Полная инструкция → `README.ru.md`](README.ru.md) · [Скачать `Dictor.dmg`](https://github.com/Oleg-Iakushev/dictor/releases/latest)

---

![Dictor macOS UI — Native Menu Bar, 2-Step Onboarding, and Floating Recording HUD](docs/assets/showcase-en.png)

---

## Why Dictor?

Most local dictation apps on macOS bundle multi-gigabyte Whisper models or heavy Electron/Python runtimes that choke 8 GB Macs and add 1–3 seconds of latency. **Dictor** links Telegram's quantized INT4 [`tinyasr`](https://github.com/dkaraush/tinyasr) engine statically into a **1.3 MB native Swift app**:

| Feature | **Dictor** | Whisper-based apps (Superwhisper / MacWhisper) | Apple Dictation |
| :--- | :--- | :--- | :--- |
| **Tail latency (Apple M3)** | **~45 ms** (incremental decode) | 500–2500 ms | 300–1000 ms |
| **RAM footprint (with model)** | **~80–105 MB** (8 GB Mac friendly) | 800 MB – 3.5 GB | System daemon |
| **Binary size** | **1.3 MB** (+ 36 MB bundled models) | 150 MB – 1.5 GB+ | Built-in |
| **Russian accuracy (FLEURS WER)** | **5.1%** (`tinyasr` `en-ru-uk`) | ~5–8% (large-v3) | 10.8% |
| **Auto-mute YouTube / Spotify** | **Yes** (native CoreAudio Mute) | Paid / optional | No |
| **100% Offline & Free** | **Yes (GPL-3.0)** | Freemium / Paid | Partial |

---

## Highlights

- **⚡ Instant Push-to-Talk (~45 ms):** INT4 Zapformer runs natively via ARM NEON / `i8mm` + Apple GCD on all P-cores. Audio is streamed incrementally *while you speak*, so only the final tail is decoded on release.
- **🌍 Multilingual & Bilingual UI:** One bundled 36 MB model covers **Russian, English, and Ukrainian** with automatic punctuation (`tinypar`). Interface supports **English & Russian** with automatic system detection.
- **⌨️ Zero-Conflict Hotkeys:** `Right ⌘` (default), `Right ⌥`, or `Left ⌃ + ⌥`. Accidental chords (like `Right ⌘ + C`) silently cancel recording and pass through untouched; `Esc` cancels cleanly.
- **🔇 Auto-Mutes Background Media:** Native CoreAudio Mute silences YouTube, Spotify, or any audio while recording and restores it on release (never unmutes if you were already muted).
- **📋 Clipboard-Safe Pasting:** Preserves your entire clipboard with `TransientType` markers for clipboard managers and restores it cleanly even across rapid back-to-back dictations.
- **🎧 AirPods-Friendly & 1-Click Updates:** Microphone runs *only* while holding the key (no 24/7 orange dot, no Bluetooth HFP lock). Signed EdDSA updates via Sparkle 2 right from the menu bar.

---

## Install on macOS (Apple Silicon M1–M4, macOS 14+)

1. Download **`Dictor-vX.Y.Z-macOS-arm64.dmg`** from [**Releases**](https://github.com/Oleg-Iakushev/dictor/releases/latest) (models are bundled inside — works offline immediately).
2. Open the `.dmg` and drag **Dictor** into **Applications**.
3. Launch **Dictor** and complete the 2-step setup (**Microphone** → **Accessibility**).
   - *Gatekeeper note:* Dictor is open-source and ad-hoc signed. On first launch, allow it in **System Settings → Privacy & Security → Open Anyway** (or run once: `xattr -cr /Applications/Dictor.app`).
4. Hold **Right `⌘`**, speak, and release.

---

<details>
<summary><strong>🤖 For AI Agents / Automated Install</strong></summary>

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

Then guide the user through the 2-step onboarding window (**Microphone** and **Accessibility**) and test holding **Right `⌘`**. See [`llms.txt`](llms.txt) for full machine-readable metadata.

</details>

<details>
<summary><strong>🛠️ Build from Source & Architecture</strong></summary>

Requires macOS 14+ (Apple Silicon), Swift 6+ (Command Line Tools), and Rust (`cargo`):

```bash
git clone https://github.com/Oleg-Iakushev/dictor.git
cd dictor/macos

./Scripts/build-tinyasr.sh        # Build static libtinyasr.a (pinned commit)
./Scripts/setup-models.sh         # Download en-ru-uk.tzf, silero_vad.onnx, tinypar.tpar
swift run DictorTests             # Run all unit, shared-vector, and live ASR tests
./Scripts/package-dmg.sh v1.4.0   # Build self-contained Dictor.dmg
```

- [`docs/specs/dictor-spec.md`](docs/specs/dictor-spec.md) — cross-platform behavioral specification.
- [`shared/test-vectors/`](shared/test-vectors/) — shared JSON test vectors for macOS & future Windows parity.
- [`macos/`](macos/) — native SwiftPM package (`CTinyASR`, `DictorCore`, `Dictor`, `DictorTests`).
- [`windows/`](windows/) — planned native Rust client (`dictor.exe`).

</details>

---

## License & Attribution

Licensed under **GNU General Public License v3.0 or later** ([`LICENSE`](LICENSE)).

- Speech recognition engine & INT4 models: [`dkaraush/tinyasr`](https://github.com/dkaraush/tinyasr) / [`TelegramMessenger/TinyASR`](https://huggingface.co/TelegramMessenger/TinyASR) (GPL-3.0-or-later)
- Voice Activity Detection: [`Silero VAD`](https://github.com/snakers4/silero-vad) (MIT)
- Training corpus attribution: [`YODAS v3`](https://huggingface.co/datasets/espnet/yodas3) (ESPnet, CC BY 3.0)
