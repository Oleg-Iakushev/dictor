import DictorCore
import Foundation

private func waitUntil(timeout: TimeInterval = 2.0, _ condition: @escaping @MainActor () -> Bool) async throws {
    let deadline = CFAbsoluteTimeGetCurrent() + timeout
    while CFAbsoluteTimeGetCurrent() < deadline {
        if await condition() { return }
        try await Task.sleep(nanoseconds: 10_000_000)
    }
    let ok = await condition()
    try expect(ok, "Timed out waiting for condition after \(timeout)s")
}

private final class AsyncGate: @unchecked Sendable {
    private let lock = NSLock()
    private var released = false
    private var continuations: [CheckedContinuation<Void, Never>] = []

    func wait() async {
        await withCheckedContinuation { cont in
            lock.withLock {
                if released {
                    cont.resume()
                } else {
                    continuations.append(cont)
                }
            }
        }
    }

    func open() {
        let toResume: [CheckedContinuation<Void, Never>] = lock.withLock {
            released = true
            let list = continuations
            continuations.removeAll()
            return list
        }
        for c in toResume { c.resume() }
    }
}

private final class MockASR: ASRProviding, @unchecked Sendable {
    private let lock = NSLock()
    var resultText = "Привет."
    var firstFinishGate: AsyncGate?
    var firstFinishDoneGate: AsyncGate?
    var pushedSampleCount = 0
    var cancelCount = 0
    private var finishCallCount = 0
    private var activeID: UUID?

    func loadModels(from directory: URL) async throws {}
    func startSession(id: UUID, language: DictorLanguage) {
        lock.withLock { activeID = id }
    }
    func push(samples: [Float], sessionID: UUID) {
        lock.withLock {
            if activeID == sessionID { pushedSampleCount += samples.count }
        }
    }
    func finishSession(sessionID: UUID) async -> String {
        let (gateToWait, doneGate): (AsyncGate?, AsyncGate?) = lock.withLock {
            finishCallCount += 1
            return finishCallCount == 1 ? (firstFinishGate, firstFinishDoneGate) : (nil, nil)
        }
        if let gateToWait {
            await gateToWait.wait()
        }
        defer { doneGate?.open() }
        return lock.withLock {
            guard activeID == sessionID else { return "" }
            activeID = nil
            return resultText
        }
    }
    func cancelSession(sessionID: UUID) {
        lock.withLock {
            if activeID == sessionID { activeID = nil }
            cancelCount += 1
        }
    }
}

private final class MockAudio: AudioCapturing, @unchecked Sendable {
    var onSamples: (@Sendable ([Float]) -> Void)?
    var startCount = 0
    var stopCount = 0
    var lastStopFlush: Bool?

    func start(
        onSamples: @escaping @Sendable ([Float]) -> Void,
        onLevel: @escaping @Sendable (Float) -> Void,
        onInterrupted: @escaping @Sendable () -> Void
    ) throws {
        startCount += 1
        self.onSamples = onSamples
    }

    func stop(flush: Bool) {
        stopCount += 1
        lastStopFlush = flush
        onSamples = nil
    }
}

private final class MockHotkey: HotkeyMonitoring, @unchecked Sendable {
    var startCount = 0
    var resetCount = 0
    var isRecording: (@Sendable () -> Bool)?
    var onStart: (@Sendable () -> Void)?
    var onEnd: (@Sendable () -> Void)?
    var onCancel: (@Sendable () -> Void)?

    func start(
        trigger: HotkeyTrigger,
        isRecording: @escaping @Sendable () -> Bool,
        onPressStart: @escaping @Sendable () -> Void,
        onPressEnd: @escaping @Sendable () -> Void,
        onCancel: @escaping @Sendable () -> Void
    ) -> Bool {
        startCount += 1
        self.isRecording = isRecording
        self.onStart = onPressStart
        self.onEnd = onPressEnd
        self.onCancel = onCancel
        return true
    }

    func updateTrigger(_ trigger: HotkeyTrigger) {}

    func reset() {
        resetCount += 1
    }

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
                    canRecord: { true },
                    now: { timeBox.get() }
                )
            }

            await MainActor.run { controller.start() }
            try await waitUntil { controller.state == .ready }
            try expectEqual(hotkey.isRecording?(), false)

            hotkey.onStart?()
            try await waitUntil {
                if case .recording = controller.state { return true }
                return false
            }
            try expectEqual(hotkey.isRecording?(), true)
            audio.onSamples?([0.1, 0.2, 0.3])

            timeBox.set(10.5)
            hotkey.onEnd?()
            try await waitUntil { controller.state == .ready && !inserter.inserted.isEmpty }

            let inserted = await MainActor.run { inserter.inserted }
            try expectEqual(inserted, ["Привет."])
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
                    canRecord: { true },
                    now: { timeBox.get() }
                )
            }

            await MainActor.run { controller.start() }
            try await waitUntil { controller.state == .ready }

            hotkey.onStart?()
            try await waitUntil {
                if case .recording = controller.state { return true }
                return false
            }
            timeBox.set(20.1) // 100 ms < 200 ms
            hotkey.onEnd?()
            try await waitUntil { controller.state == .ready }

            let inserted = await MainActor.run { inserter.inserted }
            try expectEqual(inserted, [])
            try expectEqual(asr.cancelCount, 1)
        },
        TestCase(name: "DictationControllerTests.secondSessionSurvivesStaleFinishFromCancelledFirstSession") {
            let gate = AsyncGate()
            let doneGate = AsyncGate()
            let asr = MockASR()
            asr.firstFinishGate = gate
            asr.firstFinishDoneGate = doneGate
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
                    canRecord: { true },
                    now: { timeBox.get() }
                )
            }

            await MainActor.run { controller.start() }
            try await waitUntil { controller.state == .ready }

            // Session 1: start -> release -> cancel while finish is blocked on gate
            hotkey.onStart?()
            try await waitUntil {
                if case .recording = controller.state { return true }
                return false
            }
            timeBox.set(30.5)
            hotkey.onEnd?()
            try await waitUntil {
                if case .finalizing = controller.state { return true }
                return false
            }
            hotkey.onCancel?()
            try await waitUntil { controller.state == .ready }

            // Session 2: start while Session 1's finish is still suspended on gate
            timeBox.set(31.0)
            hotkey.onStart?()
            try await waitUntil {
                if case .recording = controller.state { return true }
                return false
            }

            // Release Session 1's stale finish now — wait deterministically until it exits
            gate.open()
            await doneGate.wait()

            timeBox.set(31.5)
            hotkey.onEnd?()
            try await waitUntil { controller.state == .ready && !inserter.inserted.isEmpty }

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
                    canRecord: { true },
                    now: { timeBox.get() }
                )
            }

            await MainActor.run { controller.start() }
            try await waitUntil { controller.state == .ready }

            // 1. Normal dictation
            hotkey.onStart?()
            try await waitUntil {
                if case .recording = controller.state { return true }
                return false
            }
            try expectEqual(muter.muteCount, 1)
            try expectEqual(muter.restoreCount, 0)

            timeBox.set(40.5)
            hotkey.onEnd?()
            try await waitUntil { controller.state == .ready }
            try expectEqual(muter.restoreCount, 1)

            // 2. Cancelled dictation
            timeBox.set(41.0)
            hotkey.onStart?()
            try await waitUntil {
                if case .recording = controller.state { return true }
                return false
            }
            try expectEqual(muter.muteCount, 2)
            hotkey.onCancel?()
            try await waitUntil { controller.state == .ready }
            try expectEqual(muter.restoreCount, 2)

            // 3. Disabled toggle
            await MainActor.run { controller.muteWhileRecording = false }
            timeBox.set(42.0)
            hotkey.onStart?()
            try await waitUntil {
                if case .recording = controller.state { return true }
                return false
            }
            try expectEqual(muter.muteCount, 2)
            hotkey.onCancel?()
            try await waitUntil { controller.state == .ready }
        },
        TestCase(name: "DictationControllerTests.startWithoutHotkeyDoesNotCreateEventTap") {
            let asr = MockASR()
            let audio = MockAudio()
            let hotkey = MockHotkey()
            let inserter = MockInserter()
            let muter = MockMuter()

            let controller = await MainActor.run {
                DictationController(
                    asr: asr,
                    audio: audio,
                    hotkey: hotkey,
                    inserter: inserter,
                    outputMuter: muter,
                    canRecord: { true }
                )
            }

            await MainActor.run { controller.start(startHotkey: false) }
            try await waitUntil { controller.state == .ready }
            let activeBefore = await MainActor.run { controller.hotkeyActive }
            try expectEqual(activeBefore, false)
            try expectEqual(hotkey.startCount, 0)

            let started = await MainActor.run { controller.startHotkeyMonitor() }
            try expectEqual(started, true)
            try expectEqual(hotkey.startCount, 1)
        },
        TestCase(name: "DictationControllerTests.missingMicPermissionBlocksRecordingAndMute") {
            let asr = MockASR()
            let audio = MockAudio()
            let hotkey = MockHotkey()
            let inserter = await MainActor.run { MockInserter() }
            let muter = MockMuter()
            let missingFlag = LockedTime(0)

            let controller = await MainActor.run {
                let c = DictationController(
                    asr: asr,
                    audio: audio,
                    hotkey: hotkey,
                    inserter: inserter,
                    outputMuter: muter,
                    canRecord: { false }
                )
                c.onMissingMicrophonePermission = { missingFlag.set(1) }
                return c
            }

            await MainActor.run { controller.start() }
            try await waitUntil { controller.state == .ready }

            hotkey.onStart?()
            try await waitUntil { missingFlag.get() == 1 }

            let state = await MainActor.run { controller.state }
            try expectEqual(state, .ready)
            try expectEqual(audio.startCount, 0)
            try expectEqual(muter.muteCount, 0)
            try expectEqual(hotkey.resetCount, 1)
        },
        TestCase(name: "DictationControllerTests.cancelActiveSessionRestoresMuteWithoutFlushingAudio") {
            let asr = MockASR()
            let audio = MockAudio()
            let hotkey = MockHotkey()
            let inserter = await MainActor.run { MockInserter() }
            let muter = MockMuter()
            let timeBox = LockedTime(50.0)

            let controller = await MainActor.run {
                DictationController(
                    asr: asr,
                    audio: audio,
                    hotkey: hotkey,
                    inserter: inserter,
                    outputMuter: muter,
                    canRecord: { true },
                    now: { timeBox.get() }
                )
            }

            await MainActor.run { controller.start() }
            try await waitUntil { controller.state == .ready }

            hotkey.onStart?()
            try await waitUntil {
                if case .recording = controller.state { return true }
                return false
            }
            try expectEqual(muter.muteCount, 1)

            await MainActor.run { controller.cancelActiveSession() }
            try await waitUntil { controller.state == .ready }
            try expectEqual(muter.restoreCount, 1)
            try expectEqual(audio.lastStopFlush, false)
            try expectEqual(hotkey.resetCount, 1)
        }
    ]
}

private final class LockedTime: @unchecked Sendable {
    private let lock = NSLock()
    private var value: TimeInterval
    init(_ value: TimeInterval) { self.value = value }
    func get() -> TimeInterval { lock.withLock { value } }
    func set(_ v: TimeInterval) { lock.withLock { value = v } }
}
