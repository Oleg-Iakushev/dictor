import Foundation
import os

private final class AtomicRecordingFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false
    func get() -> Bool { lock.lock(); defer { lock.unlock() }; return value }
    func set(_ v: Bool) { lock.lock(); value = v; lock.unlock() }
}

@MainActor
public final class DictationController {
    private static let logger = Logger(subsystem: "com.olegiakushev.dictor", category: "DictationController")

    public private(set) var state: DictationState = .loading {
        didSet {
            if case .recording = state {
                recordingFlag.set(true)
            } else {
                recordingFlag.set(false)
            }
            if oldValue != state {
                onStateChange?(state)
            }
        }
    }

    public var onStateChange: ((DictationState) -> Void)?
    public var onAudioLevel: ((Float) -> Void)?
    public var onMissingMicrophonePermission: (() -> Void)?
    public var language: DictorLanguage = .ru
    public var muteWhileRecording: Bool = true
    public var hotkeyTrigger: HotkeyTrigger = .rightCommand {
        didSet {
            if oldValue != hotkeyTrigger {
                hotkey.updateTrigger(hotkeyTrigger)
            }
        }
    }
    public private(set) var hotkeyActive = false

    private let recordingFlag = AtomicRecordingFlag()
    private let asr: ASRProviding
    private let audio: AudioCapturing
    private let hotkey: HotkeyMonitoring
    private let inserter: TextInserting
    private let outputMuter: AudioOutputMuting
    private let modelsDirectory: URL
    private let canRecord: @Sendable () -> Bool
    private let now: @Sendable () -> TimeInterval

    public init(
        asr: ASRProviding = TinyASREngine(),
        audio: AudioCapturing = AVAudioCapture(),
        hotkey: HotkeyMonitoring = CGEventHotkeyMonitor(),
        inserter: TextInserting? = nil,
        outputMuter: AudioOutputMuting = CoreAudioOutputMuter(),
        modelsDirectory: URL = ModelLocator.resolveModelsDirectory(),
        canRecord: @escaping @Sendable () -> Bool = { Permissions.currentSetupState().hasMicrophone },
        now: @escaping @Sendable () -> TimeInterval = { CFAbsoluteTimeGetCurrent() }
    ) {
        self.asr = asr
        self.audio = audio
        self.hotkey = hotkey
        self.inserter = inserter ?? PasteboardTextInserter()
        self.outputMuter = outputMuter
        self.modelsDirectory = modelsDirectory
        self.canRecord = canRecord
        self.now = now
    }

    public func start(startHotkey: Bool = true) {
        if startHotkey {
            _ = startHotkeyMonitor()
        }
        loadModelsAsync()
    }

    @discardableResult
    public func startHotkeyMonitor() -> Bool {
        if hotkeyActive { return true }
        let flag = recordingFlag
        let ok = hotkey.start(
            trigger: hotkeyTrigger,
            isRecording: { flag.get() },
            onPressStart: { [weak self] in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    guard self.canRecord() else {
                        self.hotkey.reset()
                        self.onMissingMicrophonePermission?()
                        return
                    }
                    self.dispatch(.pressStarted(now: self.now(), sessionID: UUID()))
                }
            },
            onPressEnd: { [weak self] in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.dispatch(.pressReleased(now: self.now()))
                }
            },
            onCancel: { [weak self] in
                Task { @MainActor [weak self] in
                    self?.dispatch(.cancelled)
                }
            }
        )
        hotkeyActive = ok
        return ok
    }

    public func cancelActiveSession() {
        hotkey.reset()
        dispatch(.cancelled)
    }

    public func stop() {
        hotkey.stop()
        hotkeyActive = false
        if case .recording(let id, _) = state {
            asr.cancelSession(sessionID: id)
        } else if case .finalizing(let id) = state {
            asr.cancelSession(sessionID: id)
        }
        audio.stop(flush: false)
        outputMuter.restore()
    }

    public func reloadModels() {
        dispatch(.reloadRequested)
    }

    private func dispatch(_ event: DictationEvent) {
        let (nextState, effects) = DictationReducer.reduce(state: state, event: event)
        state = nextState
        for effect in effects {
            execute(effect)
        }
    }

    private func execute(_ effect: DictationEffect) {
        switch effect {
        case .loadModels:
            loadModelsAsync()

        case .startCaptureAndSession(let sessionID):
            if muteWhileRecording {
                outputMuter.mute()
            }
            asr.startSession(id: sessionID, language: language)
            do {
                try audio.start(
                    onSamples: { [asr] samples in
                        asr.push(samples: samples, sessionID: sessionID)
                    },
                    onLevel: { [weak self] level in
                        Task { @MainActor [weak self] in
                            self?.onAudioLevel?(level)
                        }
                    },
                    onInterrupted: { [weak self] in
                        Task { @MainActor [weak self] in
                            self?.dispatch(.cancelled)
                        }
                    }
                )
            } catch {
                Self.logger.error("Failed to start capture: \(error.localizedDescription, privacy: .public)")
                dispatch(.cancelled)
            }

        case .stopCaptureAndFinishSession(let sessionID):
            audio.stop(flush: true)
            outputMuter.restore()
            Task { @MainActor [weak self, asr] in
                let text = await asr.finishSession(sessionID: sessionID)
                self?.dispatch(.transcriptionFinished(sessionID: sessionID, text: text))
            }

        case .cancelCaptureAndSession(let sessionID):
            audio.stop(flush: false)
            outputMuter.restore()
            asr.cancelSession(sessionID: sessionID)

        case .insertText(let text):
            inserter.insert(text)
        }
    }

    private func loadModelsAsync() {
        let dir = modelsDirectory
        Task { @MainActor [weak self, asr] in
            do {
                try await asr.loadModels(from: dir)
                self?.dispatch(.modelsLoaded)
            } catch let asrErr as ASRError {
                Self.logger.error("Failed to load models: \(asrErr.localizedDescription, privacy: .public)")
                switch asrErr {
                case .missingRequiredFile(let name):
                    self?.dispatch(.modelsFailed(.missingModelFile(name)))
                case .loadFailed(let reason):
                    self?.dispatch(.modelsFailed(.modelLoadFailed(reason)))
                case .sessionFailed(let reason):
                    self?.dispatch(.modelsFailed(.unexpected(reason)))
                case .notLoaded:
                    self?.dispatch(.modelsFailed(.unexpected("not loaded")))
                }
            } catch {
                Self.logger.error("Failed to load models: \(error.localizedDescription, privacy: .public)")
                self?.dispatch(.modelsFailed(.unexpected(error.localizedDescription)))
            }
        }
    }
}
