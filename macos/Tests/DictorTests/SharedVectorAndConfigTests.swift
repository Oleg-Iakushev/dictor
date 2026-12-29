import DictorCore
import Foundation

private struct TextVector: Decodable {
    let name: String
    let words: [ASRWord]
    let expected: String
}

private struct StateVector: Decodable {
    let name: String
    let minHoldDuration: Double
    let pressAt: Double
    let releaseAt: Double
    let expectedStateAfterRelease: String
    let expectedEffect: String
}

func linkingSmokeTests() -> [TestCase] {
    [
        TestCase(name: "LinkingSmokeTests.tinyASRVersionIsV10") {
            try expectEqual(tinyASRVersion(), 10)
        }
    ]
}

func sharedVectorTests() -> [TestCase] {
    [
        TestCase(name: "SharedVectorTests.textAssemblerVectorsMatch") {
            let url = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
                .deletingLastPathComponent()
                .appendingPathComponent("shared/test-vectors/text-assembler.json")
            let data = try Data(contentsOf: url)
            let vectors = try JSONDecoder().decode([TextVector].self, from: data)
            try expect(!vectors.isEmpty)
            for v in vectors {
                try expectEqual(TextAssembler.assemble(v.words), v.expected, v.name)
            }
        },
        TestCase(name: "SharedVectorTests.dictationStateVectorsMatch") {
            let url = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
                .deletingLastPathComponent()
                .appendingPathComponent("shared/test-vectors/dictation-state.json")
            let data = try Data(contentsOf: url)
            let vectors = try JSONDecoder().decode([StateVector].self, from: data)
            try expect(!vectors.isEmpty)
            for v in vectors {
                let id = UUID()
                let (s1, _) = DictationReducer.reduce(state: .ready, event: .pressStarted(now: v.pressAt, sessionID: id), minHoldDuration: v.minHoldDuration)
                let (s2, e2) = DictationReducer.reduce(state: s1, event: .pressReleased(now: v.releaseAt), minHoldDuration: v.minHoldDuration)
                if v.expectedStateAfterRelease == "ready" {
                    try expectEqual(s2, .ready, v.name)
                } else if v.expectedStateAfterRelease == "finalizing" {
                    try expectEqual(s2, .finalizing(sessionID: id), v.name)
                }
                if v.expectedEffect == "cancel" {
                    try expectEqual(e2, [.cancelCaptureAndSession(sessionID: id)], v.name)
                } else if v.expectedEffect == "finish" {
                    try expectEqual(e2, [.stopCaptureAndFinishSession(sessionID: id)], v.name)
                }
            }
        }
    ]
}

func configAndLocatorTests() -> [TestCase] {
    [
        TestCase(name: "ModelLocatorTests.prefersBundledModelsOverAppSupport") {
            let root = FileManager.default.temporaryDirectory.appendingPathComponent("dictor-loc-\(UUID().uuidString)")
            defer { try? FileManager.default.removeItem(at: root) }

            let bundleRes = root.appendingPathComponent("Resources")
            let bundledModels = bundleRes.appendingPathComponent("models")
            let appSupport = root.appendingPathComponent("AppSupport")
            try FileManager.default.createDirectory(at: bundledModels, withIntermediateDirectories: true)
            try FileManager.default.createDirectory(at: appSupport, withIntermediateDirectories: true)

            // Before files exist in bundle -> falls back to appSupport
            try expectEqual(
                ModelLocator.resolveModelsDirectory(bundleResourceURL: bundleRes, appSupportDirectory: appSupport),
                appSupport
            )

            // Once required files exist in bundle -> prefers bundled models
            FileManager.default.createFile(atPath: bundledModels.appendingPathComponent("en-ru-uk.tzf").path, contents: Data([1]))
            FileManager.default.createFile(atPath: bundledModels.appendingPathComponent("silero_vad.onnx").path, contents: Data([1]))
            try expectEqual(
                ModelLocator.resolveModelsDirectory(bundleResourceURL: bundleRes, appSupportDirectory: appSupport).standardizedFileURL.path,
                bundledModels.standardizedFileURL.path
            )
        },
        TestCase(name: "DictorLanguageTests.allThreeLanguagesHaveValidCodes") {
            try expectEqual(DictorLanguage.ru.hudBadge, "RU")
            try expectEqual(DictorLanguage.en.hudBadge, "EN")
            try expectEqual(DictorLanguage.uk.hudBadge, "UK")
        }
    ]
}
