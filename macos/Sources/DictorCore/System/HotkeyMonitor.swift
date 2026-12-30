import CoreGraphics
import Foundation

public enum HotkeyAction: Equatable, Sendable {
    case none
    case startRecording
    case stopRecording
    case cancelAndPassThrough
    case cancelAndSwallow
}

public struct HotkeyClassifier: Sendable {
    public static let escapeKeyCode: UInt16 = 53

    public var trigger: HotkeyTrigger {
        didSet {
            isActive = false
            cancelledWhileHeld = false
        }
    }

    private var isActive = false
    private var cancelledWhileHeld = false

    public init(trigger: HotkeyTrigger = .rightCommand) {
        self.trigger = trigger
    }

    public mutating func handleFlagsChanged(rawFlags: UInt64) -> HotkeyAction {
        let required = trigger.requiredMask
        let forbidden = trigger.forbiddenMask

        let triggerDown = (rawFlags & required) == required
        let anyTriggerDown = (rawFlags & required) != 0
        let forbiddenDown = (rawFlags & forbidden) != 0

        if !isActive {
            if !anyTriggerDown {
                cancelledWhileHeld = false
                return .none
            }
            if triggerDown && !cancelledWhileHeld && !forbiddenDown {
                isActive = true
                return .startRecording
            }
            return .none
        } else {
            if !triggerDown {
                isActive = false
                if !anyTriggerDown {
                    cancelledWhileHeld = false
                }
                return .stopRecording
            }
            if forbiddenDown {
                isActive = false
                cancelledWhileHeld = true
                return .cancelAndPassThrough
            }
            return .none
        }
    }

    public mutating func reset() {
        isActive = false
        cancelledWhileHeld = false
    }

    public mutating func handleKeyDown(keyCode: UInt16, isActivelyRecording: Bool = true) -> HotkeyAction {
        guard isActive else { return .none }
        isActive = false
        cancelledWhileHeld = true
        guard isActivelyRecording else { return .none }
        if keyCode == Self.escapeKeyCode {
            return .cancelAndSwallow
        }
        return .cancelAndPassThrough
    }
}

public protocol HotkeyMonitoring: Sendable {
    func start(
        trigger: HotkeyTrigger,
        isRecording: @escaping @Sendable () -> Bool,
        onPressStart: @escaping @Sendable () -> Void,
        onPressEnd: @escaping @Sendable () -> Void,
        onCancel: @escaping @Sendable () -> Void
    ) -> Bool
    func updateTrigger(_ trigger: HotkeyTrigger)
    func reset()
    func stop()
}

public final class CGEventHotkeyMonitor: HotkeyMonitoring, @unchecked Sendable {
    private let lock = NSLock()
    private var classifier = HotkeyClassifier()
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var isRecordingPredicate: (@Sendable () -> Bool)?
    private var onPressStart: (@Sendable () -> Void)?
    private var onPressEnd: (@Sendable () -> Void)?
    private var onCancel: (@Sendable () -> Void)?

    public init() {}

    deinit {
        stop()
    }

    public func start(
        trigger: HotkeyTrigger,
        isRecording: @escaping @Sendable () -> Bool,
        onPressStart: @escaping @Sendable () -> Void,
        onPressEnd: @escaping @Sendable () -> Void,
        onCancel: @escaping @Sendable () -> Void
    ) -> Bool {
        stop()

        lock.lock()
        self.classifier = HotkeyClassifier(trigger: trigger)
        self.isRecordingPredicate = isRecording
        self.onPressStart = onPressStart
        self.onPressEnd = onPressEnd
        self.onCancel = onCancel
        lock.unlock()

        let mask = (1 << CGEventType.flagsChanged.rawValue) | (1 << CGEventType.keyDown.rawValue)
        let refcon = Unmanaged.passUnretained(self).toOpaque()

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(mask),
            callback: { _, type, event, userInfo in
                guard let userInfo else {
                    return Unmanaged.passUnretained(event)
                }
                let monitor = Unmanaged<CGEventHotkeyMonitor>.fromOpaque(userInfo).takeUnretainedValue()
                return monitor.handleEvent(type: type, event: event)
            },
            userInfo: refcon
        ) else {
            return false
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)

        lock.lock()
        self.eventTap = tap
        self.runLoopSource = source
        lock.unlock()

        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        return true
    }

    public func updateTrigger(_ trigger: HotkeyTrigger) {
        lock.lock()
        classifier.trigger = trigger
        lock.unlock()
    }

    public func reset() {
        lock.lock()
        classifier.reset()
        lock.unlock()
    }

    public func stop() {
        lock.lock()
        let tap = eventTap
        let source = runLoopSource
        eventTap = nil
        runLoopSource = nil
        isRecordingPredicate = nil
        onPressStart = nil
        onPressEnd = nil
        onCancel = nil
        lock.unlock()

        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
        }
        if let source {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
    }

    private func handleEvent(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            lock.lock()
            let tap = eventTap
            let wasRecording = isRecordingPredicate?() ?? false
            classifier.reset()
            let cancelCb = onCancel
            lock.unlock()
            if let tap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            if wasRecording {
                cancelCb?()
            }
            return Unmanaged.passUnretained(event)
        }

        if event.getIntegerValueField(.eventSourceUserData) == PasteboardTextInserter.syntheticEventUserData {
            return Unmanaged.passUnretained(event)
        }

        lock.lock()
        let recordingNow = isRecordingPredicate?() ?? false
        let action: HotkeyAction
        switch type {
        case .flagsChanged:
            action = classifier.handleFlagsChanged(rawFlags: event.flags.rawValue)
        case .keyDown:
            let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
            action = classifier.handleKeyDown(keyCode: keyCode, isActivelyRecording: recordingNow)
        default:
            action = .none
        }
        let startCb = onPressStart
        let endCb = onPressEnd
        let cancelCb = onCancel
        lock.unlock()

        switch action {
        case .none:
            return Unmanaged.passUnretained(event)
        case .startRecording:
            startCb?()
            return Unmanaged.passUnretained(event)
        case .stopRecording:
            endCb?()
            return Unmanaged.passUnretained(event)
        case .cancelAndPassThrough:
            cancelCb?()
            return Unmanaged.passUnretained(event)
        case .cancelAndSwallow:
            cancelCb?()
            return nil
        }
    }
}
