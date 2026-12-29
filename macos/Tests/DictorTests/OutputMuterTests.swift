import CoreAudio
import Foundation
import DictorCore

private final class FakeAudioOutputBackend: AudioOutputBackend, @unchecked Sendable {
    var defaultDevice: AudioDeviceID? = 72
    var supportsMute = true
    var muted: [AudioDeviceID: Bool] = [72: false]
    var volumes: [AudioDeviceID: Float] = [72: 0.7]
    var setMuteCalls: [(AudioDeviceID, Bool)] = []
    var setVolumeCalls: [(AudioDeviceID, Float)] = []

    func defaultOutputDeviceID() -> AudioDeviceID? { defaultDevice }
    func isMuteSupported(deviceID: AudioDeviceID) -> Bool { supportsMute }
    func isMuted(deviceID: AudioDeviceID) -> Bool? { muted[deviceID] }
    func setMuted(deviceID: AudioDeviceID, _ value: Bool) -> Bool {
        muted[deviceID] = value
        setMuteCalls.append((deviceID, value))
        return true
    }
    func volume(deviceID: AudioDeviceID) -> Float? { volumes[deviceID] }
    func setVolume(deviceID: AudioDeviceID, _ value: Float) -> Bool {
        volumes[deviceID] = value
        setVolumeCalls.append((deviceID, value))
        return true
    }
}

func outputMuterTests() -> [TestCase] {
    [
        TestCase(name: "OutputMuterTests.mutesUnmutedDeviceAndRestoresOnRelease") {
            let backend = FakeAudioOutputBackend()
            let muter = CoreAudioOutputMuter(backend: backend)

            muter.mute()
            try expectEqual(backend.muted[72], true)

            muter.restore()
            try expectEqual(backend.muted[72], false)
            try expectEqual(backend.setMuteCalls.count, 2)
        },
        TestCase(name: "OutputMuterTests.doesNotUnmuteIfUserWasAlreadyMuted") {
            let backend = FakeAudioOutputBackend()
            backend.muted[72] = true
            let muter = CoreAudioOutputMuter(backend: backend)

            muter.mute()
            muter.restore()

            try expectEqual(backend.muted[72], true)
            try expectEqual(backend.setMuteCalls.count, 0)
        },
        TestCase(name: "OutputMuterTests.doubleMuteDoesNotLoseOriginalState") {
            let backend = FakeAudioOutputBackend()
            let muter = CoreAudioOutputMuter(backend: backend)

            muter.mute()
            muter.mute()
            muter.restore()

            try expectEqual(backend.muted[72], false)
            try expectEqual(backend.setMuteCalls.count, 2)
        },
        TestCase(name: "OutputMuterTests.fallsBackToVolumeZeroWhenMuteNotSupported") {
            let backend = FakeAudioOutputBackend()
            backend.supportsMute = false
            backend.volumes[72] = 0.65
            let muter = CoreAudioOutputMuter(backend: backend)

            muter.mute()
            try expectEqual(backend.volumes[72], 0.0)

            muter.restore()
            try expectEqual(backend.volumes[72], 0.65)
        }
    ]
}
