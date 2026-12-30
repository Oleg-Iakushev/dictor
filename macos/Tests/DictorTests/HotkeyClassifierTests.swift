import DictorCore
import Foundation

func hotkeyClassifierTests() -> [TestCase] {
    [
        TestCase(name: "HotkeyClassifierTests.rightCommandDownAndUpStartsAndStops") {
            var c = HotkeyClassifier(trigger: .rightCommand)
            try expectEqual(c.handleFlagsChanged(rawFlags: 0x10), .startRecording)
            try expectEqual(c.handleFlagsChanged(rawFlags: 0x00), .stopRecording)
        },
        TestCase(name: "HotkeyClassifierTests.rightOptionPresetWorksAndIgnoresLeftOption") {
            var c = HotkeyClassifier(trigger: .rightOption)
            try expectEqual(c.handleFlagsChanged(rawFlags: 0x20), .none) // Left Alt ignored
            try expectEqual(c.handleFlagsChanged(rawFlags: 0x40), .startRecording) // Right Alt
            try expectEqual(c.handleFlagsChanged(rawFlags: 0x00), .stopRecording)
        },
        TestCase(name: "HotkeyClassifierTests.leftControlOptionPresetRequiresBothModifiers") {
            var c = HotkeyClassifier(trigger: .leftControlOption)
            try expectEqual(c.handleFlagsChanged(rawFlags: 0x01), .none) // Left Ctrl alone
            try expectEqual(c.handleFlagsChanged(rawFlags: 0x01 | 0x20), .startRecording) // Left Ctrl + Left Alt
            try expectEqual(c.handleFlagsChanged(rawFlags: 0x01), .stopRecording) // Released Alt
            try expectEqual(c.handleFlagsChanged(rawFlags: 0x00), .none)
        },
        TestCase(name: "HotkeyClassifierTests.escWhileHeldCancelsAndSwallowsOnlyWhenRecording") {
            var c = HotkeyClassifier(trigger: .rightCommand)
            try expectEqual(c.handleFlagsChanged(rawFlags: 0x10), .startRecording)
            try expectEqual(c.handleKeyDown(keyCode: 53, isActivelyRecording: true), .cancelAndSwallow)
            try expectEqual(c.handleFlagsChanged(rawFlags: 0x00), .none)

            try expectEqual(c.handleFlagsChanged(rawFlags: 0x10), .startRecording)
            try expectEqual(c.handleKeyDown(keyCode: 53, isActivelyRecording: false), .none)
        },
        TestCase(name: "HotkeyClassifierTests.letterChordCancelsAndPassesThrough") {
            var c = HotkeyClassifier(trigger: .rightCommand)
            try expectEqual(c.handleFlagsChanged(rawFlags: 0x10), .startRecording)
            try expectEqual(c.handleKeyDown(keyCode: 8), .cancelAndPassThrough)
            try expectEqual(c.handleFlagsChanged(rawFlags: 0x00), .none)
        },
        TestCase(name: "HotkeyClassifierTests.resetClearsStuckActiveState") {
            var c = HotkeyClassifier(trigger: .rightCommand)
            try expectEqual(c.handleFlagsChanged(rawFlags: 0x10), .startRecording)
            c.reset()
            // After reset (e.g., sleep or tapDisabledByTimeout), next press starts cleanly
            try expectEqual(c.handleFlagsChanged(rawFlags: 0x10), .startRecording)
            try expectEqual(c.handleFlagsChanged(rawFlags: 0x00), .stopRecording)
        }
    ]
}
