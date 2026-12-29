import AudioToolbox
import CoreAudio
import Foundation

public protocol AudioOutputMuting: Sendable {
    func mute()
    func restore()
}

public protocol AudioOutputBackend: Sendable {
    func defaultOutputDeviceID() -> AudioDeviceID?
    func isMuteSupported(deviceID: AudioDeviceID) -> Bool
    func isMuted(deviceID: AudioDeviceID) -> Bool?
    func setMuted(deviceID: AudioDeviceID, _ value: Bool) -> Bool
    func volume(deviceID: AudioDeviceID) -> Float?
    func setVolume(deviceID: AudioDeviceID, _ value: Float) -> Bool
}

public struct SystemCoreAudioBackend: AudioOutputBackend {
    public init() {}

    public func defaultOutputDeviceID() -> AudioDeviceID? {
        var devID = AudioDeviceID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &addr,
            0,
            nil,
            &size,
            &devID
        )
        guard status == noErr, devID != AudioDeviceID(kAudioObjectUnknown) else { return nil }
        return devID
    }

    public func isMuteSupported(deviceID: AudioDeviceID) -> Bool {
        var addr = muteAddress()
        guard AudioObjectHasProperty(deviceID, &addr) else { return false }
        var settable: DarwinBoolean = false
        let status = AudioObjectIsPropertySettable(deviceID, &addr, &settable)
        return status == noErr && settable.boolValue
    }

    public func isMuted(deviceID: AudioDeviceID) -> Bool? {
        var addr = muteAddress()
        var value: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        let status = AudioObjectGetPropertyData(deviceID, &addr, 0, nil, &size, &value)
        guard status == noErr else { return nil }
        return value != 0
    }

    public func setMuted(deviceID: AudioDeviceID, _ value: Bool) -> Bool {
        var addr = muteAddress()
        var v: UInt32 = value ? 1 : 0
        let size = UInt32(MemoryLayout<UInt32>.size)
        return AudioObjectSetPropertyData(deviceID, &addr, 0, nil, size, &v) == noErr
    }

    public func volume(deviceID: AudioDeviceID) -> Float? {
        var addr = volumeAddress()
        guard AudioObjectHasProperty(deviceID, &addr) else { return nil }
        var value: Float32 = 0
        var size = UInt32(MemoryLayout<Float32>.size)
        let status = AudioObjectGetPropertyData(deviceID, &addr, 0, nil, &size, &value)
        guard status == noErr else { return nil }
        return value
    }

    public func setVolume(deviceID: AudioDeviceID, _ value: Float) -> Bool {
        var addr = volumeAddress()
        guard AudioObjectHasProperty(deviceID, &addr) else { return false }
        var settable: DarwinBoolean = false
        guard AudioObjectIsPropertySettable(deviceID, &addr, &settable) == noErr, settable.boolValue else {
            return false
        }
        var v: Float32 = min(max(value, 0.0), 1.0)
        let size = UInt32(MemoryLayout<Float32>.size)
        return AudioObjectSetPropertyData(deviceID, &addr, 0, nil, size, &v) == noErr
    }

    private func muteAddress() -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioObjectPropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
    }

    private func volumeAddress() -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
    }
}

public final class CoreAudioOutputMuter: AudioOutputMuting, @unchecked Sendable {
    private enum SavedState {
        case unmuteDevice(AudioDeviceID)
        case restoreVolume(AudioDeviceID, Float)
    }

    private let backend: AudioOutputBackend
    private let lock = NSLock()
    private var savedState: SavedState?

    public init(backend: AudioOutputBackend = SystemCoreAudioBackend()) {
        self.backend = backend
    }

    deinit {
        restore()
    }

    public func mute() {
        lock.lock()
        defer { lock.unlock() }
        // Idempotent: never overwrite savedState if already muted by us
        guard savedState == nil else { return }
        guard let deviceID = backend.defaultOutputDeviceID() else { return }

        if backend.isMuteSupported(deviceID: deviceID) {
            guard backend.isMuted(deviceID: deviceID) == false else { return }
            if backend.setMuted(deviceID: deviceID, true) {
                savedState = .unmuteDevice(deviceID)
            }
        } else if let prevVol = backend.volume(deviceID: deviceID), prevVol > 0 {
            if backend.setVolume(deviceID: deviceID, 0.0) {
                savedState = .restoreVolume(deviceID, prevVol)
            }
        }
    }

    public func restore() {
        lock.lock()
        let stateToRestore = savedState
        savedState = nil
        lock.unlock()

        guard let stateToRestore else { return }
        switch stateToRestore {
        case .unmuteDevice(let deviceID):
            _ = backend.setMuted(deviceID: deviceID, false)
        case .restoreVolume(let deviceID, let vol):
            _ = backend.setVolume(deviceID: deviceID, vol)
        }
    }
}
