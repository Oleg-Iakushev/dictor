@preconcurrency import AVFoundation
import Foundation

private final class SyncConverterInput: @unchecked Sendable {
    var provided = false
    let buffer: AVAudioPCMBuffer
    init(_ buffer: AVAudioPCMBuffer) { self.buffer = buffer }
}

public enum AudioMath {
    public static func computeRMS(_ samples: [Float]) -> Float {
        guard !samples.isEmpty else { return 0 }
        var sumSq: Double = 0
        for s in samples {
            let d = Double(s)
            sumSq += d * d
        }
        let rms = sqrt(sumSq / Double(samples.count))
        return Float(min(max(rms, 0.0), 1.0))
    }

    /// Maps linear RMS [0, 1] to a perceptually responsive [0, 1] visual level using a dB scale (-55 dB .. -12 dB).
    public static func normalizedLevel(rms: Float) -> Float {
        guard rms > 1e-6 else { return 0 }
        let db = 20.0 * log10(Double(rms))
        let minDb = -55.0
        let maxDb = -12.0
        let norm = (db - minDb) / (maxDb - minDb)
        return Float(min(max(norm, 0.0), 1.0))
    }
}

public enum AudioCaptureError: Error, LocalizedError, Sendable {
    case invalidInputFormat
    case converterCreationFailed

    public var errorDescription: String? {
        switch self {
        case .invalidInputFormat:
            return "Не удалось получить формат системного микрофона"
        case .converterCreationFailed:
            return "Не удалось создать аудио-конвертер в 16 kHz mono"
        }
    }
}

public protocol AudioCapturing: Sendable {
    func start(
        onSamples: @escaping @Sendable ([Float]) -> Void,
        onLevel: @escaping @Sendable (Float) -> Void,
        onInterrupted: @escaping @Sendable () -> Void
    ) throws
    func stop(flush: Bool)
}

public final class AVAudioCapture: AudioCapturing, @unchecked Sendable {
    private static let targetSampleRate: Double = 16_000
    private static let chunkSamples = 3_200 // 200 ms at 16 kHz
    private static let levelInterval: TimeInterval = 1.0 / 30.0

    private let lock = NSLock()
    private var engine: AVAudioEngine?
    private var converter: AVAudioConverter?
    private var targetFormat: AVAudioFormat?
    private var pendingSamples: [Float] = []
    private var lastLevelTime: TimeInterval = 0
    private var onSamplesCallback: (@Sendable ([Float]) -> Void)?
    private var onLevelCallback: (@Sendable (Float) -> Void)?
    private var configObserver: NSObjectProtocol?

    public init() {}

    deinit {
        stop(flush: false)
    }

    public func start(
        onSamples: @escaping @Sendable ([Float]) -> Void,
        onLevel: @escaping @Sendable (Float) -> Void,
        onInterrupted: @escaping @Sendable () -> Void
    ) throws {
        stop(flush: false)

        let newEngine = AVAudioEngine()
        let inputNode = newEngine.inputNode
        let inputFormat = inputNode.outputFormat(forBus: 0)
        guard inputFormat.sampleRate > 0, inputFormat.channelCount > 0 else {
            throw AudioCaptureError.invalidInputFormat
        }

        guard let outFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: Self.targetSampleRate,
            channels: 1,
            interleaved: false
        ) else {
            throw AudioCaptureError.converterCreationFailed
        }

        guard let conv = AVAudioConverter(from: inputFormat, to: outFormat) else {
            throw AudioCaptureError.converterCreationFailed
        }

        lock.lock()
        self.engine = newEngine
        self.converter = conv
        self.targetFormat = outFormat
        self.pendingSamples.removeAll(keepingCapacity: true)
        self.lastLevelTime = 0
        self.onSamplesCallback = onSamples
        self.onLevelCallback = onLevel
        self.configObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange,
            object: newEngine,
            queue: nil
        ) { [weak self] _ in
            self?.stop(flush: false)
            onInterrupted()
        }
        lock.unlock()

        inputNode.installTap(onBus: 0, bufferSize: 2048, format: inputFormat) { [weak self] buffer, _ in
            self?.processInputBuffer(buffer)
        }

        do {
            try newEngine.start()
        } catch {
            stop(flush: false)
            throw error
        }
    }

    public func stop(flush: Bool) {
        var observerToRemove: NSObjectProtocol?
        var engineToStop: AVAudioEngine?
        var remaining: [Float] = []
        var samplesCb: (@Sendable ([Float]) -> Void)?

        lock.lock()
        observerToRemove = configObserver
        configObserver = nil
        engineToStop = engine
        engine = nil
        converter = nil
        targetFormat = nil
        if flush && !pendingSamples.isEmpty {
            remaining = pendingSamples
            samplesCb = onSamplesCallback
        }
        pendingSamples.removeAll(keepingCapacity: true)
        onSamplesCallback = nil
        onLevelCallback = nil
        lock.unlock()

        if let observer = observerToRemove {
            NotificationCenter.default.removeObserver(observer)
        }
        if let eng = engineToStop {
            eng.inputNode.removeTap(onBus: 0)
            eng.stop()
        }
        if !remaining.isEmpty, let cb = samplesCb {
            cb(remaining)
        }
    }

    private func processInputBuffer(_ buffer: AVAudioPCMBuffer) {
        lock.lock()
        guard let conv = converter, let outFormat = targetFormat else {
            lock.unlock()
            return
        }

        let ratio = Self.targetSampleRate / buffer.format.sampleRate
        let outCapacity = AVAudioFrameCount(ceil(Double(buffer.frameLength) * ratio)) + 64
        guard let outBuffer = AVAudioPCMBuffer(pcmFormat: outFormat, frameCapacity: outCapacity) else {
            lock.unlock()
            return
        }

        var error: NSError?
        let inputBox = SyncConverterInput(buffer)
        let status = conv.convert(to: outBuffer, error: &error) { _, outStatus in
            if inputBox.provided {
                outStatus.pointee = .noDataNow
                return nil
            }
            inputBox.provided = true
            outStatus.pointee = .haveData
            return inputBox.buffer
        }

        guard status != .error, error == nil, outBuffer.frameLength > 0,
              let channelData = outBuffer.floatChannelData?[0] else {
            lock.unlock()
            return
        }

        let samples = Array(UnsafeBufferPointer(start: channelData, count: Int(outBuffer.frameLength)))
        pendingSamples.append(contentsOf: samples)

        var chunkToEmit: [Float]?
        if pendingSamples.count >= Self.chunkSamples {
            chunkToEmit = pendingSamples
            pendingSamples.removeAll(keepingCapacity: true)
        }

        let now = CFAbsoluteTimeGetCurrent()
        var levelToEmit: Float?
        if now - lastLevelTime >= Self.levelInterval {
            lastLevelTime = now
            levelToEmit = AudioMath.computeRMS(samples)
        }

        let samplesCb = onSamplesCallback
        let levelCb = onLevelCallback
        lock.unlock()

        if let level = levelToEmit {
            levelCb?(level)
        }
        if let chunk = chunkToEmit {
            samplesCb?(chunk)
        }
    }
}
