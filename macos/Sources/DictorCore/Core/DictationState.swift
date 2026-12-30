import Foundation

public enum DictorError: Equatable, Sendable {
    case missingModelFile(String)
    case modelLoadFailed(String)
    case unexpected(String)
}

public enum DictationState: Equatable, Sendable {
    case loading
    case ready
    case recording(sessionID: UUID, startedAt: TimeInterval)
    case finalizing(sessionID: UUID)
    case error(DictorError)
}

public enum DictationEvent: Equatable, Sendable {
    case modelsLoaded
    case modelsFailed(DictorError)
    case pressStarted(now: TimeInterval, sessionID: UUID)
    case pressReleased(now: TimeInterval)
    case cancelled
    case transcriptionFinished(sessionID: UUID, text: String)
    case transcriptionFailed(sessionID: UUID, message: String)
    case reloadRequested
}

public enum DictationEffect: Equatable, Sendable {
    case loadModels
    case startCaptureAndSession(sessionID: UUID)
    case stopCaptureAndFinishSession(sessionID: UUID)
    case cancelCaptureAndSession(sessionID: UUID)
    case insertText(String)
}

public enum DictationReducer {
    public static let defaultMinHoldDuration: TimeInterval = 0.20

    public static func reduce(
        state: DictationState,
        event: DictationEvent,
        minHoldDuration: TimeInterval = defaultMinHoldDuration
    ) -> (DictationState, [DictationEffect]) {
        switch (state, event) {
        case (.loading, .modelsLoaded):
            return (.ready, [])

        case (.loading, .modelsFailed(let error)):
            return (.error(error), [])

        case (.error, .reloadRequested):
            return (.loading, [.loadModels])

        case (.ready, .pressStarted(let now, let sessionID)):
            return (.recording(sessionID: sessionID, startedAt: now), [.startCaptureAndSession(sessionID: sessionID)])

        case (.recording(let sessionID, let startedAt), .pressReleased(let now)):
            if now - startedAt < minHoldDuration {
                return (.ready, [.cancelCaptureAndSession(sessionID: sessionID)])
            }
            return (.finalizing(sessionID: sessionID), [.stopCaptureAndFinishSession(sessionID: sessionID)])

        case (.recording(let sessionID, _), .cancelled):
            return (.ready, [.cancelCaptureAndSession(sessionID: sessionID)])

        case (.finalizing(let activeID), .transcriptionFinished(let sessionID, let text)):
            guard activeID == sessionID else {
                return (state, [])
            }
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                return (.ready, [])
            }
            return (.ready, [.insertText(trimmed)])

        case (.finalizing(let activeID), .transcriptionFailed(let sessionID, _)):
            guard activeID == sessionID else {
                return (state, [])
            }
            return (.ready, [])

        case (.finalizing(let sessionID), .cancelled):
            return (.ready, [.cancelCaptureAndSession(sessionID: sessionID)])

        default:
            return (state, [])
        }
    }
}
