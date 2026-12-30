import Foundation

struct TestFailure: Error, CustomStringConvertible {
    let description: String
}

struct TestSkip: Error, CustomStringConvertible {
    let description: String
}

struct TestCase {
    let name: String
    let body: @Sendable () async throws -> Void
}

func expect(_ condition: @autoclosure () -> Bool, _ message: String = "Expectation failed", file: String = #fileID, line: Int = #line) throws {
    if !condition() {
        throw TestFailure(description: "\(file):\(line): \(message)")
    }
}

func expectEqual<T: Equatable>(_ actual: T, _ expected: T, _ message: String = "", file: String = #fileID, line: Int = #line) throws {
    if actual != expected {
        let prefix = message.isEmpty ? "" : "\(message) — "
        throw TestFailure(description: "\(file):\(line): \(prefix)expected \(expected), got \(actual)")
    }
}

func expectThrows(_ body: () throws -> Void, _ message: String = "Expected error to be thrown", file: String = #fileID, line: Int = #line) throws {
    do {
        try body()
    } catch {
        return
    }
    throw TestFailure(description: "\(file):\(line): \(message)")
}

@main
struct DictorTestMain {
    static func main() async {
        let args = CommandLine.arguments
        var filter: String?
        if let idx = args.firstIndex(of: "--filter"), idx + 1 < args.count {
            filter = args[idx + 1]
        }

        var allTests: [TestCase] = []
        allTests.append(contentsOf: linkingSmokeTests())
        allTests.append(contentsOf: sharedVectorTests())
        allTests.append(contentsOf: dictationStateTests())
        allTests.append(contentsOf: configAndLocatorTests())
        allTests.append(contentsOf: asrEngineIntegrationTests())
        allTests.append(contentsOf: audioMathTests())
        allTests.append(contentsOf: hotkeyClassifierTests())
        allTests.append(contentsOf: textInserterTests())
        allTests.append(contentsOf: dictationControllerTests())
        allTests.append(contentsOf: outputMuterTests())
        allTests.append(contentsOf: localizationTests())
        allTests.append(contentsOf: permissionsTests())
        allTests.append(contentsOf: settingsStoreTests())

        let selected = filter.map { f in allTests.filter { $0.name.localizedCaseInsensitiveContains(f) } } ?? allTests
        if selected.isEmpty {
            fputs("ERROR: No tests matched filter '\(filter ?? "")'\n", stderr)
            exit(1)
        }

        var passed = 0
        var skipped = 0
        var failed = 0

        for tc in selected {
            do {
                try await tc.body()
                print("PASS  \(tc.name)")
                passed += 1
            } catch let skip as TestSkip {
                print("SKIP  \(tc.name): \(skip)")
                skipped += 1
            } catch {
                fputs("FAIL  \(tc.name): \(error)\n", stderr)
                failed += 1
            }
        }

        print("\nSummary: \(passed) passed, \(skipped) skipped, \(failed) failed (total \(selected.count))")
        exit(failed == 0 ? 0 : 1)
    }
}
