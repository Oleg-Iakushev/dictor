# Dictor — Cross-Platform Architecture Specification

## 1. Purpose

**Dictor** is a fast, 100% offline Push-to-Talk voice dictation app for desktop (macOS Apple Silicon and Windows x64) powered by [`dkaraush/tinyasr`](https://github.com/dkaraush/tinyasr) (INT4 quantized Zapformer, API v10).

Core design principles:
- **Zero hacks, single source of truth:** one process, one finite state machine (`DictationState`), zero background daemons or IPC.
- **Instant response (~40–80 ms after release):** model stays resident in RAM (~46 MB); audio chunks are pushed incrementally to `tinyasr_file_push` during recording so most decoding happens before key release.
- **Privacy & offline-first:** zero cloud calls, zero telemetry; release bundles ship with quantized models inside (`en-ru-uk.tzf`, `silero_vad.onnx`, `tinypar.tpar`).
- **Zero interference with daily workflow:** microphone starts only while the PTT key is held; system audio output is muted during recording and restored immediately; clipboard is preserved around `⌘V` / `Ctrl+V` insertion.

---

## 2. Shared Behavioral Contract (macOS & Windows)

Both clients MUST pass the shared JSON test vectors in `shared/test-vectors/`.

### 2.1. Supported Languages (`en-ru-uk.tzf`)
- `"ru"` — Русский (`RU`, default)
- `"en"` — English (`EN`)
- `"uk"` — Українська (`UK`)

`tinyasr` v10 accepts exactly one language code per `tinyasr_file_new` session (`beam = 4`).

### 2.2. State Machine (`DictationReducer`)
States:
- `loading` -> `ready` (on `modelsLoaded`) or `error(message)` (on `modelsFailed`)
- `error` -> `loading` (on `reloadRequested`, effect: `loadModels`)
- `ready` -> `recording(sessionID, startedAt)` (on `pressStarted`, effect: `startCaptureAndSession(sessionID)`)
- `recording(sessionID, startedAt)`:
  - `pressReleased(now)`:
    - if `now - startedAt < 0.20s` -> `ready`, effect: `cancelCaptureAndSession(sessionID)` (no paste, no clipboard touch)
    - else -> `finalizing(sessionID)`, effect: `stopCaptureAndFinishSession(sessionID)`
  - `cancelled` -> `ready`, effect: `cancelCaptureAndSession(sessionID)`
- `finalizing(activeID)`:
  - `transcriptionFinished(sessionID, text)`: ignore if `sessionID != activeID`; trim whitespace; if non-empty -> `ready` + `insertText(trimmed)`; else -> `ready` (no effects).
  - `transcriptionFailed(sessionID, _)` -> if `sessionID == activeID` -> `ready`.
  - `cancelled` -> `ready`, effect: `cancelCaptureAndSession(activeID)`.

### 2.3. Text Assembly (`TextAssembler`)
Input: JSON array of `{"text": String, "start": Double, "end": Double, "join": Bool?}` from `tinyasr_file_next`.
Rule:
- If `join == true`: append `text` directly (handles `\n` / `\n\n` from `tinypar` and no-space tokens).
- Else if output is non-empty and does not end with `\n`: append `" " + text`.
- Else: append `text`.
- Final result is trimmed of leading/trailing whitespace and newlines.

### 2.4. ASR Session Isolation
- Every `startSession(id)`, `push(samples, sessionID)`, `finishSession(sessionID)`, `cancelSession(sessionID)` is tagged with `sessionID`.
- Operations with a mismatched `sessionID` are silently ignored so a late finish from a cancelled session can never clobber a newly started recording.
- `startSession` must NEVER block the UI / hotkey thread.

### 2.5. Push-to-Talk Hotkey & Chord Protection
- Preset modifier triggers (no swallowing of normal shortcuts):
  - macOS: `Right ⌘` (default), `Right ⌥`, `Left ⌃ + ⌥`
  - Windows: `Right Ctrl` (default), `Right Alt`, `Left Ctrl + Alt`
- Pressing any letter/other modifier while holding the trigger cancels recording silently and passes the key through untouched (e.g. `Right ⌘ + C` still copies).
- Pressing `Esc` while actively recording cancels recording AND swallows `Esc` (so active dialogs don't close); outside `recording`, `Esc` is never swallowed.
- Synthetic paste events (`⌘V` / `Ctrl+V`) are tagged so the hotkey hook ignores its own paste.

### 2.6. Audio Capture & Output Mute
- **Capture:** on-demand only (stopped in `ready` — no 24/7 mic indicator, no Bluetooth HFP lock). Resampled to 16 kHz mono Float32 `[-1, 1]`, pushed in ~200 ms chunks (`3200` samples). Visual level uses perceptual dB scale (`-55 dB .. -12 dB` -> `0..1`).
- **Output mute (default ON, persisted toggle):** mutes default output device on recording start (skipping if already muted by user), restores immediately on release, cancel, or app exit.

### 2.7. Clipboard-Safe Text Insertion
- Snapshot all clipboard items -> write UTF-8 text + transient/auto-generated markers -> post synthetic `⌘V` / `Ctrl+V` -> after `150 ms`, restore snapshot ONLY if clipboard sequence/changeCount has not changed.

---

## 3. Platform Implementations

- **macOS (`macos/`):** Swift 6 (SwiftPM, AppKit, AVFoundation, CoreGraphics, CoreAudio, ServiceManagement) statically linked against `libtinyasr.a` (`arm64`) with Apple GCD (`dispatch_apply_f`) across P-cores. Packaged as signed `Dictor.app` inside `Dictor-<version>-macOS-arm64.dmg` with models bundled in `Contents/Resources/models/`.
- **Windows (`windows/`):** Single native Rust binary (`dictor.exe`) depending directly on `tinyasr` crate (`x86_64` AVX2/AVX-512) + `windows-rs` (`WASAPI` capture & `IAudioEndpointVolume` mute, `SetWindowsHookExW` low-level keyboard hook, `SendInput` `Ctrl+V`, system tray icon, non-activating layered HUD window).
