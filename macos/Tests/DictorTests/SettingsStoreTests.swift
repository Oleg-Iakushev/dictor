import DictorCore
import Foundation

func settingsStoreTests() -> [TestCase] {
    [
        TestCase(name: "SettingsStoreTests.defaultsAndPersistence") {
            let suiteName = "dictor.test.settings.\(UUID().uuidString)"
            guard let defaults = UserDefaults(suiteName: suiteName) else {
                throw TestFailure(description: "Failed to create isolated UserDefaults suite")
            }
            defer { defaults.removePersistentDomain(forName: suiteName) }

            let store = SettingsStore(defaults: defaults, preferredLanguagesProvider: { ["en-US"] })
            try expectEqual(store.hasPriorAppLaunch, false)
            try expectEqual(store.muteWhileRecording, true)
            try expectEqual(store.dictationLanguage, .en)
            try expectEqual(store.hotkeyTrigger, .rightCommand)
            try expectEqual(store.appLanguage, .auto)
            try expectEqual(store.lastLaunchedBuildFingerprint, nil)

            store.muteWhileRecording = false
            store.dictationLanguage = .ru
            store.hotkeyTrigger = .rightOption
            store.appLanguage = .ru
            store.lastLaunchedBuildFingerprint = "1.3.0|1.3.0|123"

            try expectEqual(store.hasPriorAppLaunch, true)
            try expectEqual(store.muteWhileRecording, false)
            try expectEqual(store.dictationLanguage, .ru)
            try expectEqual(store.hotkeyTrigger, .rightOption)
            try expectEqual(store.appLanguage, .ru)
            try expectEqual(store.lastLaunchedBuildFingerprint, "1.3.0|1.3.0|123")
        }
    ]
}
