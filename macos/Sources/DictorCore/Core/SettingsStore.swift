import Foundation

public final class SettingsStore: @unchecked Sendable {
    public enum Keys {
        public static let muteWhileRecording = "muteWhileRecording"
        public static let dictationLanguage = "dictorLanguage"
        public static let hotkeyTrigger = "hotkeyTrigger"
        public static let appLanguage = "appLanguage"
        public static let buildFingerprint = "lastLaunchedBuildFingerprint"
        public static let sparkleLaunchedBefore = "SUHasLaunchedBefore"
    }

    private let defaults: UserDefaults
    private let preferredLanguagesProvider: () -> [String]

    public init(
        defaults: UserDefaults = .standard,
        preferredLanguagesProvider: @escaping () -> [String] = { Locale.preferredLanguages }
    ) {
        self.defaults = defaults
        self.preferredLanguagesProvider = preferredLanguagesProvider
    }

    public var muteWhileRecording: Bool {
        get { defaults.object(forKey: Keys.muteWhileRecording) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Keys.muteWhileRecording) }
    }

    public var dictationLanguage: DictorLanguage {
        get {
            defaults.string(forKey: Keys.dictationLanguage)
                .flatMap(DictorLanguage.init)
                ?? DictorLanguage.defaultForSystem(preferredLanguages: preferredLanguagesProvider())
        }
        set { defaults.set(newValue.rawValue, forKey: Keys.dictationLanguage) }
    }

    public var hotkeyTrigger: HotkeyTrigger {
        get {
            defaults.string(forKey: Keys.hotkeyTrigger)
                .flatMap(HotkeyTrigger.init)
                ?? .rightCommand
        }
        set { defaults.set(newValue.rawValue, forKey: Keys.hotkeyTrigger) }
    }

    public var appLanguage: AppLanguagePreference {
        get {
            defaults.string(forKey: Keys.appLanguage)
                .flatMap(AppLanguagePreference.init)
                ?? .auto
        }
        set { defaults.set(newValue.rawValue, forKey: Keys.appLanguage) }
    }

    public var lastLaunchedBuildFingerprint: String? {
        get { defaults.string(forKey: Keys.buildFingerprint) }
        set { defaults.set(newValue, forKey: Keys.buildFingerprint) }
    }

    public var hasPriorAppLaunch: Bool {
        defaults.object(forKey: Keys.dictationLanguage) != nil
            || defaults.object(forKey: Keys.hotkeyTrigger) != nil
            || defaults.object(forKey: Keys.muteWhileRecording) != nil
            || defaults.object(forKey: Keys.appLanguage) != nil
            || defaults.object(forKey: Keys.sparkleLaunchedBefore) != nil
    }
}
