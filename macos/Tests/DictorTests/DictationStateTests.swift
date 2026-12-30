import Foundation
import DictorCore

func dictationStateTests() -> [TestCase] {
    [
        TestCase(name: "DictationStateTests.loadingToReadyAndErrorAndReload") {
            let (s1, e1) = DictationReducer.reduce(state: .loading, event: .modelsLoaded)
            try expectEqual(s1, .ready)
            try expectEqual(e1, [])

            let (s2, e2) = DictationReducer.reduce(state: .loading, event: .modelsFailed(.missingModelFile("en-ru-uk.tzf")))
            try expectEqual(s2, .error(.missingModelFile("en-ru-uk.tzf")))
            try expectEqual(e2, [])

            let (s3, e3) = DictationReducer.reduce(state: s2, event: .reloadRequested)
            try expectEqual(s3, .loading)
            try expectEqual(e3, [.loadModels])
        },
        TestCase(name: "DictationStateTests.happyPathHoldOver200ms") {
            let id = UUID()
            let (s1, e1) = DictationReducer.reduce(state: .ready, event: .pressStarted(now: 1.0, sessionID: id))
            try expectEqual(s1, .recording(sessionID: id, startedAt: 1.0))
            try expectEqual(e1, [.startCaptureAndSession(sessionID: id)])

            let (s2, e2) = DictationReducer.reduce(state: s1, event: .pressReleased(now: 1.5))
            try expectEqual(s2, .finalizing(sessionID: id))
            try expectEqual(e2, [.stopCaptureAndFinishSession(sessionID: id)])

            let (s3, e3) = DictationReducer.reduce(state: s2, event: .transcriptionFinished(sessionID: id, text: "Привет."))
            try expectEqual(s3, .ready)
            try expectEqual(e3, [.insertText("Привет.")])
        },
        TestCase(name: "DictationStateTests.shortTapUnder200msCancelsWithoutPaste") {
            let id = UUID()
            let (s1, _) = DictationReducer.reduce(state: .ready, event: .pressStarted(now: 1.0, sessionID: id))
            let (s2, e2) = DictationReducer.reduce(state: s1, event: .pressReleased(now: 1.15))
            try expectEqual(s2, .ready)
            try expectEqual(e2, [.cancelCaptureAndSession(sessionID: id)])
        },
        TestCase(name: "DictationStateTests.emptyTranscriptionDoesNotInsert") {
            let id = UUID()
            let (s, e) = DictationReducer.reduce(state: .finalizing(sessionID: id), event: .transcriptionFinished(sessionID: id, text: ""))
            try expectEqual(s, .ready)
            try expectEqual(e, [])
        },
        TestCase(name: "DictationStateTests.cancelWhileRecording") {
            let id = UUID()
            let (s, e) = DictationReducer.reduce(state: .recording(sessionID: id, startedAt: 1.0), event: .cancelled)
            try expectEqual(s, .ready)
            try expectEqual(e, [.cancelCaptureAndSession(sessionID: id)])
        },
        TestCase(name: "DictationStateTests.staleSessionCompletionIsIgnored") {
            let id1 = UUID()
            let id2 = UUID()
            let (s1, e1) = DictationReducer.reduce(state: .finalizing(sessionID: id2), event: .transcriptionFinished(sessionID: id1, text: "старое"))
            try expectEqual(s1, .finalizing(sessionID: id2))
            try expectEqual(e1, [])

            let (s2, e2) = DictationReducer.reduce(state: .ready, event: .transcriptionFinished(sessionID: id1, text: "старое"))
            try expectEqual(s2, .ready)
            try expectEqual(e2, [])
        },
        TestCase(name: "DictationStateTests.pressIgnoredWhileLoadingOrFinalizing") {
            let id = UUID()
            let (s1, e1) = DictationReducer.reduce(state: .loading, event: .pressStarted(now: 1.0, sessionID: id))
            try expectEqual(s1, .loading)
            try expectEqual(e1, [])

            let active = UUID()
            let (s2, e2) = DictationReducer.reduce(state: .finalizing(sessionID: active), event: .pressStarted(now: 2.0, sessionID: id))
            try expectEqual(s2, .finalizing(sessionID: active))
            try expectEqual(e2, [])
        }
    ]
}
