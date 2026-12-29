import CTinyASR
import Foundation
import os

public enum ASRError: Error, LocalizedError, Sendable {
    case missingRequiredFile(String)
    case loadFailed(String)
    case sessionFailed(String)
    case notLoaded

    public var errorDescription: String? {
        switch self {
        case .missingRequiredFile(let name):
            return "Не найден обязательный файл модели: \(name)"
        case .loadFailed(let reason):
            return "Ошибка загрузки модели TinyASR: \(reason)"
        case .sessionFailed(let reason):
            return "Ошибка запуска сессии TinyASR: \(reason)"
        case .notLoaded:
            return "Модели TinyASR не загружены"
        }
    }
}

public protocol ASRProviding: Sendable {
    func loadModels(from directory: URL) async throws
    func startSession(id: UUID, language: DictorLanguage)
    func push(samples: [Float], sessionID: UUID)
    func finishSession(sessionID: UUID) async -> String
    func cancelSession(sessionID: UUID)
}

public final class TinyASREngine: ASRProviding, @unchecked Sendable {
    private static let logger = Logger(subsystem: "com.olegiakushev.dictor", category: "TinyASREngine")

    private let asrQueue = DispatchQueue(label: "dictor.asr", qos: .userInteractive)
    private var models: OpaquePointer?
    private var activeFile: OpaquePointer?
    private var activeSessionID: UUID?
    private var accumulatedWords: [ASRWord] = []

    public init() {}

    deinit {
        if let f = activeFile {
            tinyasr_file_free(f)
            activeFile = nil
        }
        if let m = models {
            tinyasr_free(m)
            models = nil
        }
    }

    public func loadModels(from directory: URL) async throws {
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            asrQueue.async {
                do {
                    let fm = FileManager.default
                    let asrURL = directory.appendingPathComponent("en-ru-uk.tzf")
                    let vadURL = directory.appendingPathComponent("silero_vad.onnx")
                    let paraURL = directory.appendingPathComponent("tinypar.tpar")

                    guard fm.fileExists(atPath: asrURL.path) else {
                        throw ASRError.missingRequiredFile("en-ru-uk.tzf")
                    }
                    guard fm.fileExists(atPath: vadURL.path) else {
                        throw ASRError.missingRequiredFile("silero_vad.onnx")
                    }

                    if let f = self.activeFile {
                        tinyasr_file_free(f)
                        self.activeFile = nil
                        self.activeSessionID = nil
                    }
                    if let m = self.models {
                        tinyasr_free(m)
                        self.models = nil
                    }

                    var errBuf = [CChar](repeating: 0, count: 512)
                    guard let loaded = tinyasr_load_file(asrURL.path, vadURL.path, &errBuf, errBuf.count) else {
                        let reason = Self.cStringMessage(errBuf)
                        throw ASRError.loadFailed(reason.isEmpty ? "unknown error" : reason)
                    }

                    if fm.fileExists(atPath: paraURL.path) {
                        var paraErr = [CChar](repeating: 0, count: 512)
                        if tinyasr_set_para_file(loaded, paraURL.path, &paraErr, paraErr.count) == 0 {
                            let msg = Self.cStringMessage(paraErr)
                            Self.logger.warning("Optional tinypar.tpar failed to load: \(msg, privacy: .public)")
                        }
                    }

                    let perfCores = dictor_perf_core_count()
                    tinyasr_set_parallel_for(loaded, dictor_gcd_parallel_for, nil, perfCores)

                    self.models = loaded
                    cont.resume()
                } catch {
                    cont.resume(throwing: error)
                }
            }
        }
    }

    public func startSession(id: UUID, language: DictorLanguage) {
        asrQueue.async {
            guard let m = self.models else {
                Self.logger.error("startSession called before models loaded")
                return
            }
            if let existing = self.activeFile {
                tinyasr_file_free(existing)
                self.activeFile = nil
            }
            self.activeSessionID = nil
            self.accumulatedWords.removeAll(keepingCapacity: true)

            var errBuf = [CChar](repeating: 0, count: 512)
            guard let file = tinyasr_file_new(m, language.rawValue, 4, &errBuf, errBuf.count) else {
                let reason = Self.cStringMessage(errBuf)
                Self.logger.error("tinyasr_file_new failed: \(reason, privacy: .public)")
                return
            }
            self.activeFile = file
            self.activeSessionID = id
        }
    }

    public func push(samples: [Float], sessionID: UUID) {
        guard !samples.isEmpty else { return }
        asrQueue.async {
            guard self.activeSessionID == sessionID, let file = self.activeFile else { return }
            samples.withUnsafeBufferPointer { buf in
                guard let base = buf.baseAddress else { return }
                tinyasr_file_push(file, base, buf.count)
            }
            self.drainReadyPieces(file: file)
        }
    }

    public func finishSession(sessionID: UUID) async -> String {
        await withCheckedContinuation { cont in
            asrQueue.async {
                guard self.activeSessionID == sessionID, let file = self.activeFile else {
                    cont.resume(returning: "")
                    return
                }
                tinyasr_file_finish(file)
                self.drainReadyPieces(file: file)
                tinyasr_file_free(file)
                self.activeFile = nil
                self.activeSessionID = nil

                let result = TextAssembler.assemble(self.accumulatedWords)
                self.accumulatedWords.removeAll(keepingCapacity: true)
                cont.resume(returning: result)
            }
        }
    }

    public func cancelSession(sessionID: UUID) {
        asrQueue.async {
            guard self.activeSessionID == sessionID else { return }
            if let file = self.activeFile {
                tinyasr_file_free(file)
                self.activeFile = nil
            }
            self.activeSessionID = nil
            self.accumulatedWords.removeAll(keepingCapacity: true)
        }
    }

    private func drainReadyPieces(file: OpaquePointer) {
        while let cstr = tinyasr_file_next(file) {
            let json = String(cString: cstr)
            do {
                let words = try TextAssembler.parseJSON(json)
                accumulatedWords.append(contentsOf: words)
            } catch {
                Self.logger.warning("Failed to decode tinyasr JSON: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    private static func cStringMessage(_ buf: [CChar]) -> String {
        let bytes = buf.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
        return String(decoding: bytes, as: UTF8.self)
    }
}
