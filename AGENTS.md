# AGENTS.md — Dictor Fast Context Guide

Read this file first to orient in <30 seconds before touching any code.

## What This Project Is

**Dictor** is a 100% offline Push-to-Talk voice dictation app powered by [`dkaraush/tinyasr`](https://github.com/dkaraush/tinyasr) (INT4 Zapformer, C API v10, GPL-3.0-or-later).

- **Repo:** `git@github.com:Oleg-Iakushev/dictor.git` (public, GPL-3.0)
- **Local workspace (macOS):** `/Users/oleg/work/dictor`
- **Installed macOS app:** `/Applications/Dictor.app`
- **Cross-platform spec:** `docs/specs/dictor-spec.md`
- **Shared parity test vectors:** `shared/test-vectors/text-assembler.json`, `shared/test-vectors/dictation-state.json`

## Non-Negotiable Architectural Invariants

1. **Single process, zero IPC, zero Python/Electron.** Static `libtinyasr.a` (`arm64`) linked directly into `DictorCore`.
2. **Single source of truth (`DictationState` + `DictationReducer`).** Never add parallel boolean flags (`isRecording`, `isProcessing`, etc.). All transitions go through `DictationReducer.reduce(...)` inside `@MainActor DictationController`.
3. **Strict `sessionID` isolation.** `startSession(id:language:)`, `push(samples:sessionID:)`, `finishSession(sessionID:)`, `cancelSession(sessionID:)` all check `activeSessionID` on `asrQueue` (`qos: .userInteractive`). `startSession` MUST stay async (never block `@MainActor` / `CGEventTap`).
4. **On-demand microphone (`AVAudioEngine`).** Stopped in `.ready` (no 24/7 orange mic dot, AirPods stay in A2DP). In `AVAudioCapture.stop()`, ALWAYS release `self.lock` BEFORE `removeObserver`/`removeTap`/`engine.stop()` (prevents AB-BA deadlock).
5. **No shortcut conflicts.** `CGEventTap` uses `.defaultTap` (single Accessibility permission for both hotkey + `⌘V`). Synthetic `⌘V` events are tagged with `PasteboardTextInserter.syntheticEventUserData` and ignored by `CGEventHotkeyMonitor`. `Esc` is swallowed ONLY when actively recording.
6. **Official public CoreAudio Mute (`OutputMuter.swift`).** Uses `kAudioDevicePropertyMute` (fallback: `VirtualMainVolume`). Never unmutes if user was already muted; always restores on release, cancel, and `deinit`. No private `MediaRemote` hacks.
7. **Model resolution (`ModelLocator`).** Checks `Bundle.main.resourceURL/models` first (release `.app`/`.dmg`), falls back to `~/Library/Application Support/Dictor/models` (dev/tests).

## Key Files Map (`macos/`)

- `Package.swift` — targets: `CTinyASR`, `DictorCore`, `Dictor`, `DictorTests`
- `Sources/CTinyASR/` — `tinyasr.h` (pinned SHA `8bdecc4d2bdd3eb53f3c7961372f8b102ea86dd0`), `shim.c` (`dispatch_apply_f` GCD hook on P-cores)
- `Sources/DictorCore/Core/` — `DictationState.swift` (pure reducer), `DictationController.swift` (`@MainActor` orchestrator), `DictorConfig.swift` (`DictorLanguage` RU/EN/UK, `HotkeyTrigger` presets, `ModelLocator`)
- `Sources/DictorCore/ASR/` — `ASREngine.swift` (incremental `tinyasr_file_push` + `beam=4`), `TextAssembler.swift`
- `Sources/DictorCore/Audio/` — `AudioCapture.swift` (16 kHz mono Float32 + dB RMS `normalizedLevel`), `OutputMuter.swift`
- `Sources/DictorCore/System/` — `HotkeyMonitor.swift`, `TextInserter.swift` (clipboard snapshot/restore + `changeCount` guard), `Permissions.swift`
- `Sources/Dictor/UI/` — `MenuBarController.swift` (custom 5-bar waveform icon), `RecordingHUD.swift` (`.darkAqua`, rolling dB waveform), `OnboardingWindow.swift`
- `Sources/Dictor/App/AppDelegate.swift` — `UserDefaults` persistence, permission polling
- `Tests/DictorTests/` — executable test runner (34 tests)

## Commands (Run from `/Users/oleg/work/dictor/macos`)

```bash
# Run full test suite (NOTE: use `swift run DictorTests`, NOT `swift test` — macOS CLT without full Xcode lacks XCTest)
swift run DictorTests

# Run subset of tests
swift run DictorTests --filter HotkeyClassifierTests

# Rebuild libtinyasr.a (only needed if updating tinyasr SHA)
./Scripts/build-tinyasr.sh

# Download dev models to ~/Library/Application Support/Dictor/models
./Scripts/setup-models.sh

# Build signed Dictor.app with bundled models
./Scripts/build-app.sh --bundle-models

# Build release DMG
./Scripts/package-dmg.sh v1.0.2
```

## Known Gotchas (Do Not Re-Learn the Hard Way)

- **Ad-hoc signing & macOS TCC:** Rebuilding `Dictor.app` changes its ad-hoc CDHash. macOS keeps the old toggle looking enabled in Accessibility/Microphone while silently returning `false` or all-zero mic audio! After reinstalling a new local build to `/Applications/Dictor.app`, reset TCC cleanly:
  ```bash
  tccutil reset Accessibility com.olegiakushev.dictor
  tccutil reset Microphone com.olegiakushev.dictor
  ```
- **Headless GitHub Actions CI (`macos-15`):** `say -v Milena` is unavailable on headless VMs (`ASREngineIntegrationTests` gracefully `TestSkip`s it). Keep tests deterministic with `AsyncGate` / `waitUntil` — never use short fixed `Task.sleep` in assertions.
- **GitHub Actions workflows (`.github/workflows/`):** Split into `macos-build.yml` (reusable single source of truth), `macos-ci.yml` (code paths only on `main`/PR), and `macos-release.yml` (tags `v*` only) so doc-only commits never trigger macOS builds.
- **Windows port (`windows/`):** Build a single native Rust binary (`dictor.exe`) directly on the `tinyasr` crate + Win32/WASAPI following `docs/specs/dictor-spec.md` and `shared/test-vectors/`.
