import Foundation
import DictorCore

private final class MockASR: ASRProviding, @unchecked Sendable {
    private let lock = NSLock()
    var resultText = "Привет."
    var finishDelayNs: UInt64 = 0
    var pushedSampleCount = 0
    var cancelCount = 0
    private var activeID: UUID?

    func loadModels(from directory: URL) async throws {}
    func startSession(id: UUID, language: DictorLanguage) {
        lock.lock()
        activeID = id
        lock.unlock()
    }
    func push(samples: [Float], sessionID: UUID) {
        lock.lock()
        if activeID == sessionID { pushedSampleCount += samples.count }
        lock.unlock()
    }
    func finishSession(sessionID: UUID) async -> String {
        if finishDelayNs > 0 {
            try? await Task.sleep(nanoseconds: finishDelayNs)
        }
        return lock.withLock {
            guard activeID == sessionID else { return "" }
            activeID = nil
            return resultText
        }
    }
    func cancelSession(sessionID: UUID) {
        lock.lock()
        if activeID == sessionID { activeID = nil }
        cancelCount += 1
        lock.unlock()
    }
}

private final class MockAudio: AudioCapturing, @unchecked Sendable {
    var onSamples: (@Sendable ([Float]) -> Void)?
    var startCount = 0
    var stopCount = 0

    func start(
        onSamples: @escaping @Sendable ([Float]) -> Void,
        onLevel: @escaping @Sendable (Float) -> Void,
        onInterrupted: @escaping @Sendable () -> Void
    ) throws {
        startCount += 1
        self.onSamples = onSamples
    }

    func updateTrigger(_ trigger: HotkeyTrigger) {}
    func stop() {
        stopCount += 1
        onSamples = nil
    }
}

private final class MockHotkey: HotkeyMonitoring, @unchecked Sendable {
    var isRecording: (@Sendable () -> Bool)?
    var onStart: (@Sendable () -> Void)?
    var onEnd: (@Sendable () -> Void)?
    var onCancel: (@Sendable () -> Void)?

    func start(trigger: HotkeyTrigger, 
        isRecording: @escaping @Sendable () -> Bool,
        onPressStart: @escaping @Sendable () -> Void,
        onPressEnd: @escaping @Sendable () -> Void,
        onCancel: @escaping @Sendable () -> Void
    ) -> Bool {
        self.isRecording = isRecording
        self.onStart = onPressStart
        self.onEnd = onPressEnd
        self.onCancel = onCancel
        return true
    }

    func updateTrigger(_ trigger: HotkeyTrigger) {}
    func stop() {
        isRecording = nil
        onStart = nil
        onEnd = nil
        onCancel = nil
    }
}

@MainActor
private final class MockInserter: TextInserting {
    var inserted: [String] = []
    func insert(_ text: String) { inserted.append(text) }
}

private final class MockMuter: AudioOutputMuting, @unchecked Sendable {
    private let lock = NSLock()
    var muteCount = 0
    var restoreCount = 0
    func mute() { lock.withLock { muteCount += 1 } }
    func restore() { lock.withLock { restoreCount += 1 } }
}

func dictationControllerTests() -> [TestCase] {
    [
        TestCase(name: "DictationControllerTests.fullDictationFlowInsertsRecognizedText") {
            let asr = MockASR()
            let audio = MockAudio()
            let hotkey = MockHotkey()
            let timeBox = LockedTime(10.0)
            let inserter = await MainActor.run { MockInserter() }
            let controller = await MainActor.run {
                DictationController(
                    asr: asr,
                    audio: audio,
                    hotkey: hotkey,
                    inserter: inserter,
                    outputMuter: MockMuter(),
                    modelsDirectory: URL(fileURLWithPath: "/tmp"),
                    now: { timeBox.get() }
                )
            }

            await MainActor.run { controller.start() }
            try await Task.sleep(nanoseconds: 50_000_000)

            let stateAfterLoad = await MainActor.run { controller.state }
            try expectEqual(stateAfterLoad, .ready)
            try expectEqual(hotkey.isRecording?(), false)

            hotkey.onStart?()
            try await Task.sleep(nanoseconds: 30_000_000)
            try expectEqual(hotkey.isRecording?(), true)
            audio.onSamples?([0.1, 0.2, 0.3])

            timeBox.set(10.5)
            hotkey.onEnd?()
            try await Task.sleep(nanoseconds: 80_000_000)

            let inserted = await MainActor.run { inserter.inserted }
            let finalState = await MainActor.run { controller.state }
            try expectEqual(inserted, ["Привет."])
            try expectEqual(finalState, .ready)
            try expectEqual(hotkey.isRecording?(), false)
            try expectEqual(asr.pushedSampleCount, 3)
            try expectEqual(audio.startCount, 1)
            try expectEqual(audio.stopCount, 1)
        },
        TestCase(name: "DictationControllerTests.shortTapCancelsWithoutInsertingText") {
            let asr = MockASR()
            let audio = MockAudio()
            let hotkey = MockHotkey()
            let timeBox = LockedTime(20.0)
            let inserter = await MainActor.run { MockInserter() }
            let controller = await MainActor.run {
                DictationController(
                    asr: asr,
                    audio: audio,
                    hotkey: hotkey,
                    inserter: inserter,
                    outputMuter: MockMuter(),
                    modelsDirectory: URL(fileURLWithPath: "/tmp"),
                    now: { timeBox.get() }
                )
            }

            await MainActor.run { controller.start() }
            try await Task.sleep(nanoseconds: 50_000_000)

            hotkey.onStart?()
            try await Task.sleep(nanoseconds: 20_000_000)
            timeBox.set(20.1) // 100 ms < 200 ms
            hotkey.onEnd?()
            try await Task.sleep(nanoseconds: 50_000_000)

            let inserted = await MainActor.run { inserter.inserted }
            let finalState = await MainActor.run { controller.state }
            try expectEqual(inserted, [])
            try expectEqual(asr.cancelCount, 1)
            try expectEqual(finalState, .ready)
        },
        TestCase(name: "DictationControllerTests.secondSessionSurvivesStaleFinishFromCancelledFirstSession") {
            let asr = MockASR()
            asr.finishDelayNs = 100_000_000
            asr.resultText = "новая фраза"
            let audio = MockAudio()
            let hotkey = MockHotkey()
            let timeBox = LockedTime(30.0)
            let inserter = await MainActor.run { MockInserter() }
            let controller = await MainActor.run {
                DictationController(
                    asr: asr,
                    audio: audio,
                    hotkey: hotkey,
                    inserter: inserter,
                    outputMuter: MockMuter(),
                    modelsDirectory: URL(fileURLWithPath: "/tmp"),
                    now: { timeBox.get() }
                )
            }

            await MainActor.run { controller.start() }
            try await Task.sleep(nanoseconds: 50_000_000)

            // Session 1: start -> release -> cancel while finalizing
            hotkey.onStart?()
            try await Task.sleep(nanoseconds: 20_000_000)
            timeBox.set(30.5)
            hotkey.onEnd?()
            try await Task.sleep(nanoseconds: 20_000_000)
            hotkey.onCancel?()
            try await Task.sleep(nanoseconds: 20_000_000)

            // Session 2: immediately start while Session 1's slow finish is still in flight
            timeBox.set(31.0)
            hotkey.onStart?()
            try await Task.sleep(nanoseconds: 120_000_000) // Session 1's stale finish completes here
            timeBox.set(31.5)
            hotkey.onEnd?()
            try await Task.sleep(nanoseconds: 150_000_000)

            let inserted = await MainActor.run { inserter.inserted }
            try expectEqual(inserted, ["новая фраза"])
        },
        TestCase(name: "DictationControllerTests.muteWhileRecordingMutesOnStartAndRestoresOnFinishAndCancel") {
            let asr = MockASR()
            let audio = MockAudio()
            let hotkey = MockHotkey()
            let muter = MockMuter()
            let timeBox = LockedTime(40.0)
            let inserter = await MainActor.run { MockInserter() }
            let controller = await MainActor.run {
                DictationController(
                    asr: asr,
                    audio: audio,
                    hotkey: hotkey,
                    inserter: inserter,
                    outputMuter: muter,
                    modelsDirectory: URL(fileURLWithPath: "/tmp"),
                    now: { timeBox.get() }
                )
            }

            await MainActor.run { controller.start() }
            try await Task.sleep(nanoseconds: 50_000_000)

            // 1. Normal dictation: mute on start, restore on release
            hotkey.onStart?()
            try await Task.sleep(nanoseconds: 20_000_000)
            try expectEqual(muter.muteCount, 1)
            try expectEqual(muter.restoreCount, 0)

            timeBox.set(40.5)
            hotkey.onEnd?()
            try await Task.sleep(nanoseconds: 50_000_000)
            try expectEqual(muter.restoreCount, 1)

            // 2. Cancelled dictation: mute on start, restore on cancel
            timeBox.set(41.0)
            hotkey.onStart?()
            try await Task.sleep(nanoseconds: 20_000_000)
            try expectEqual(muter.muteCount, 2)
            hotkey.onCancel?()
            try await Task.sleep(nanoseconds: 30_000_000)
            try expectEqual(muter.restoreCount, 2)

            // 3. Disabled toggle: no mute
            await MainActor.run { controller.muteWhileRecording = false }
            timeBox.set(42.0)
            hotkey.onStart?()
            try await Task.sleep(nanoseconds: 20_000_000)
            try expectEqual(muter.muteCount, 2)
            hotkey.onCancel?()
            try await Task.sleep(nanoseconds: 30_000_000)
        }
    ]
}

private final class LockedTime: @unchecked Sendable {
    private let lock = NSLock()
    private var value: TimeInterval
    init(_ value: TimeInterval) { self.value = value }
    func get() -> TimeInterval { lock.lock(); defer { lock.unlock() }; return value }
    func set(_ v: TimeInterval) { lock.lock(); defer { lock.unlock() }; value = v }
}
