import CoreGraphics
import Foundation

public enum DictorLanguage: String, CaseIterable, Equatable, Sendable {
    case ru
    case en
    case uk

    public var displayName: String {
        switch self {
        case .ru: return "Русский"
        case .en: return "English"
        case .uk: return "Українська"
        }
    }

    public var hudBadge: String {
        rawValue.uppercased()
    }

    public static func defaultForSystem(preferredLanguages: [String] = Locale.preferredLanguages) -> DictorLanguage {
        guard let first = preferredLanguages.first?.lowercased() else {
            return .en
        }
        if first == "ru" || first.hasPrefix("ru-") || first.hasPrefix("ru_") {
            return .ru
        }
        if first == "uk" || first.hasPrefix("uk-") || first.hasPrefix("uk_") {
            return .uk
        }
        return .en
    }
}

public enum HotkeyTrigger: String, CaseIterable, Equatable, Sendable {
    case rightCommand
    case rightOption
    case leftControlOption

    public func displayName(for locale: AppLocale) -> String {
        switch (self, locale) {
        case (.rightCommand, .ru): return "Правый ⌘"
        case (.rightOption, .ru): return "Правый ⌥"
        case (.leftControlOption, .ru): return "Левый ⌃ + ⌥"
        case (.rightCommand, .en): return "Right ⌘"
        case (.rightOption, .en): return "Right ⌥"
        case (.leftControlOption, .en): return "Left ⌃ + ⌥"
        }
    }

    // Device-dependent modifier masks from IOKit/hidsystem/IOLLEvent.h
    private static let leftCtrl: UInt64 = 0x0000_0001
    private static let leftShift: UInt64 = 0x0000_0002
    private static let rightShift: UInt64 = 0x0000_0004
    private static let leftCmd: UInt64 = 0x0000_0008
    private static let rightCmd: UInt64 = 0x0000_0010
    private static let leftAlt: UInt64 = 0x0000_0020
    private static let rightAlt: UInt64 = 0x0000_0040
    private static let rightCtrl: UInt64 = 0x0000_2000

    public var requiredMask: UInt64 {
        switch self {
        case .rightCommand:
            return Self.rightCmd
        case .rightOption:
            return Self.rightAlt
        case .leftControlOption:
            return Self.leftCtrl | Self.leftAlt
        }
    }

    public var forbiddenMask: UInt64 {
        switch self {
        case .rightCommand:
            return Self.leftCtrl | Self.rightCtrl | Self.leftShift | Self.rightShift | Self.leftCmd | Self.leftAlt | Self.rightAlt
                | CGEventFlags.maskShift.rawValue | CGEventFlags.maskControl.rawValue | CGEventFlags.maskAlternate.rawValue
        case .rightOption:
            return Self.leftCtrl | Self.rightCtrl | Self.leftShift | Self.rightShift | Self.leftCmd | Self.rightCmd | Self.leftAlt
                | CGEventFlags.maskShift.rawValue | CGEventFlags.maskControl.rawValue | CGEventFlags.maskCommand.rawValue
        case .leftControlOption:
            return Self.rightCtrl | Self.leftShift | Self.rightShift | Self.leftCmd | Self.rightCmd | Self.rightAlt
                | CGEventFlags.maskShift.rawValue | CGEventFlags.maskCommand.rawValue
        }
    }
}

public enum ModelLocator {
    public static var appSupportModelsDirectory: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return appSupport.appendingPathComponent("Dictor/models", isDirectory: true)
    }

    public static func resolveModelsDirectory(
        bundleResourceURL: URL? = Bundle.main.resourceURL,
        appSupportDirectory: URL = appSupportModelsDirectory
    ) -> URL {
        if let resURL = bundleResourceURL {
            let bundled = resURL.appendingPathComponent("models", isDirectory: true)
            if hasRequiredModels(in: bundled) {
                return bundled
            }
        }
        return appSupportDirectory
    }

    public static func hasRequiredModels(in directory: URL) -> Bool {
        let fm = FileManager.default
        return fm.fileExists(atPath: directory.appendingPathComponent("en-ru-uk.tzf").path)
            && fm.fileExists(atPath: directory.appendingPathComponent("silero_vad.onnx").path)
    }
}
