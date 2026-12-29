import AVFoundation
import Foundation
import DictorCore

private func makeTempDir() throws -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("tinyvoice-test-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

private func findRussianSayVoice() -> String? {
    let proc = Process()
    proc.executableURL = URL(fileURLWithPath: "/usr/bin/say")
    proc.arguments = ["-v", "?"]
    let pipe = Pipe()
    proc.standardOutput = pipe
    try? proc.run()
    proc.waitUntilExit()
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    guard let out = String(data: data, encoding: .utf8) else { return nil }
    for line in out.split(separator: "\n") {
        if line.contains("ru_RU") {
            let name = line.split(separator: " ").first.map(String.init)
            if let name, !name.isEmpty { return name }
        }
    }
    return nil
}

private func synthesizeRussianPCM16k(text: String) throws -> [Float] {
    guard let voice = findRussianSayVoice() else {
        throw TestSkip(description: "No ru_RU voice installed for macOS `say`")
    }
    let dir = try makeTempDir()
    defer { try? FileManager.default.removeItem(at: dir) }

    let aiff = dir.appendingPathComponent("speech.aiff")
    let wav = dir.appendingPathComponent("speech.wav")

    let say = Process()
    say.executableURL = URL(fileURLWithPath: "/usr/bin/say")
    say.arguments = ["-v", voice, "-o", aiff.path, text]
    try say.run()
    say.waitUntilExit()
    guard say.terminationStatus == 0 else {
        throw TestSkip(description: "macOS `say` unavailable in headless CI (exit \(say.terminationStatus))")
    }

    let conv = Process()
    conv.executableURL = URL(fileURLWithPath: "/usr/bin/afconvert")
    conv.arguments = ["-f", "WAVE", "-d", "LEF32@16000", "-c", "1", aiff.path, wav.path]
    try conv.run()
    conv.waitUntilExit()
    guard conv.terminationStatus == 0 else {
        throw TestSkip(description: "afconvert failed (exit \(conv.terminationStatus))")
    }

    let file = try AVAudioFile(forReading: wav)
    let frameCount = AVAudioFrameCount(file.length)
    guard let buf = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: frameCount) else {
        throw TestFailure(description: "Failed to allocate AVAudioPCMBuffer")
    }
    try file.read(into: buf)
    guard let channel = buf.floatChannelData?[0] else {
        throw TestFailure(description: "Missing float channel data")
    }
    return Array(UnsafeBufferPointer(start: channel, count: Int(buf.frameLength)))
}

func asrEngineIntegrationTests() -> [TestCase] {
    [
        TestCase(name: "ASREngineIntegrationTests.missingRequiredModelThrowsWithoutCrashing") {
            let emptyDir = try makeTempDir()
            defer { try? FileManager.default.removeItem(at: emptyDir) }

            let engine = TinyASREngine()
            var threwMissing = false
            do {
                try await engine.loadModels(from: emptyDir)
            } catch ASRError.missingRequiredFile {
                threwMissing = true
            }
            try expect(threwMissing, "Expected ASRError.missingRequiredFile for empty dir")
        },
        TestCase(name: "ASREngineIntegrationTests.missingOptionalTinyparStillLoadsCleanly") {
            let defaultDir = ModelLocator.appSupportModelsDirectory
            let asrSrc = defaultDir.appendingPathComponent("en-ru-uk.tzf")
            let vadSrc = defaultDir.appendingPathComponent("silero_vad.onnx")
            guard FileManager.default.fileExists(atPath: asrSrc.path),
                  FileManager.default.fileExists(atPath: vadSrc.path) else {
                throw TestSkip(description: "Models not installed in \(defaultDir.path)")
            }

            let tempDir = try makeTempDir()
            defer { try? FileManager.default.removeItem(at: tempDir) }
            try FileManager.default.createSymbolicLink(at: tempDir.appendingPathComponent("en-ru-uk.tzf"), withDestinationURL: asrSrc)
            try FileManager.default.createSymbolicLink(at: tempDir.appendingPathComponent("silero_vad.onnx"), withDestinationURL: vadSrc)

            let engine = TinyASREngine()
            try await engine.loadModels(from: tempDir)
        },
        TestCase(name: "ASREngineIntegrationTests.realRussianTranscriptionAndLatency") {
            let defaultDir = ModelLocator.appSupportModelsDirectory
            guard FileManager.default.fileExists(atPath: defaultDir.appendingPathComponent("en-ru-uk.tzf").path) else {
                throw TestSkip(description: "Models not installed in \(defaultDir.path)")
            }

            let samples = try synthesizeRussianPCM16k(text: "Привет, это проверка голосового ввода.")
            let audioSec = Double(samples.count) / 16_000.0

            let engine = TinyASREngine()
            try await engine.loadModels(from: defaultDir)
            let id1 = UUID()
            engine.startSession(id: id1, language: .ru)

            // Feed in 200 ms chunks (3200 samples) to exercise incremental sliding-window decoding
            let chunkSize = 3200
            var offset = 0
            while offset < samples.count {
                let end = min(offset + chunkSize, samples.count)
                engine.push(samples: Array(samples[offset..<end]), sessionID: id1)
                offset = end
            }

            let t0 = CFAbsoluteTimeGetCurrent()
            let text = await engine.finishSession(sessionID: id1)
            let elapsedMs = (CFAbsoluteTimeGetCurrent() - t0) * 1000.0

            print("  [ASR] audio=\(String(format: "%.2f", audioSec))s, finish=\(String(format: "%.1f", elapsedMs))ms, text=\"\(text)\"")
            let lower = text.lowercased()
            try expect(lower.contains("привет"), "Expected 'привет' in '\(text)'")
            try expect(lower.contains("проверка"), "Expected 'проверка' in '\(text)'")
        },
        TestCase(name: "ASREngineIntegrationTests.staleFinishDoesNotClobberNewSession") {
            let defaultDir = ModelLocator.appSupportModelsDirectory
            guard FileManager.default.fileExists(atPath: defaultDir.appendingPathComponent("en-ru-uk.tzf").path) else {
                throw TestSkip(description: "Models not installed in \(defaultDir.path)")
            }

            let samples = try synthesizeRussianPCM16k(text: "Привет, это вторая проверка.")
            let engine = TinyASREngine()
            try await engine.loadModels(from: defaultDir)

            let id1 = UUID()
            let id2 = UUID()
            engine.startSession(id: id1, language: .ru)
            engine.cancelSession(sessionID: id1)

            engine.startSession(id: id2, language: .ru)
            engine.push(samples: samples, sessionID: id2)

            // Stale finish for id1 must NOT kill id2
            let staleText = await engine.finishSession(sessionID: id1)
            try expectEqual(staleText, "")

            let text2 = await engine.finishSession(sessionID: id2)
            try expect(text2.lowercased().contains("привет"), "Expected id2 to survive stale id1 finish, got '\(text2)'")
        }
    ]
}
