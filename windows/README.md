# Dictor for Windows (Planned)

Windows implementation will be a single native Rust binary (`dictor.exe`) built directly against the `tinyasr` crate (`x86_64` AVX2 / AVX-512 SIMD) and Win32/WASAPI APIs — no Python, no Electron, no background daemons.

## Architecture Blueprint

Follow [`docs/specs/dictor-spec.md`](../docs/specs/dictor-spec.md) and validate against [`shared/test-vectors/`](../shared/test-vectors/):

- **ASR:** `tinyasr` Rust crate directly (`en-ru-uk.tzf`, `silero_vad.onnx`, `tinypar.tpar`), incremental `push()` during recording.
- **Audio Capture:** WASAPI loopback-free microphone capture (`16 kHz mono Float32`), on-demand only while PTT key is held.
- **Output Mute:** `IAudioEndpointVolume::SetMute` on the default render endpoint (restored on release/cancel/exit; skipped if already muted).
- **Hotkey:** `SetWindowsHookExW(WH_KEYBOARD_LL)` supporting `Right Ctrl` (default), `Right Alt`, `Left Ctrl + Alt` with chord protection and `Esc` cancel+swallow.
- **Text Insertion:** Win32 clipboard save/restore (`GetClipboardSequenceNumber` guard) + `SendInput` `Ctrl+V` with custom `dwExtraInfo` tag.
- **UI:** System tray icon (`Shell_NotifyIconW`) + non-activating layered HUD pill (`WS_EX_NOACTIVATE | WS_EX_TOPMOST | WS_EX_TRANSPARENT`).
