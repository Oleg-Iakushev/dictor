import DictorCore
import Foundation

func localizationTests() -> [TestCase] {
    [
        TestCase(name: "LocalizationTests.autoResolvesSystemLanguage") {
            try expectEqual(AppLanguagePreference.auto.resolved(preferredLanguages: ["ru-RU", "en-US"]), .ru)
            try expectEqual(AppLanguagePreference.auto.resolved(preferredLanguages: ["ru"]), .ru)
            try expectEqual(AppLanguagePreference.auto.resolved(preferredLanguages: ["RU_BY"]), .ru)
            try expectEqual(AppLanguagePreference.auto.resolved(preferredLanguages: ["en-US", "ru-RU"]), .en)
            try expectEqual(AppLanguagePreference.auto.resolved(preferredLanguages: ["uk-UA"]), .en)
            try expectEqual(AppLanguagePreference.auto.resolved(preferredLanguages: ["de-DE"]), .en)
            try expectEqual(AppLanguagePreference.auto.resolved(preferredLanguages: []), .en)
        },
        TestCase(name: "LocalizationTests.explicitPreferenceOverridesSystem") {
            try expectEqual(AppLanguagePreference.en.resolved(preferredLanguages: ["ru-RU"]), .en)
            try expectEqual(AppLanguagePreference.ru.resolved(preferredLanguages: ["en-US"]), .ru)
        },
        TestCase(name: "LocalizationTests.defaultDictationLanguageFollowsSystem") {
            try expectEqual(DictorLanguage.defaultForSystem(preferredLanguages: ["ru-RU"]), .ru)
            try expectEqual(DictorLanguage.defaultForSystem(preferredLanguages: ["uk-UA"]), .uk)
            try expectEqual(DictorLanguage.defaultForSystem(preferredLanguages: ["en-US"]), .en)
            try expectEqual(DictorLanguage.defaultForSystem(preferredLanguages: ["ja-JP"]), .en)
            try expectEqual(DictorLanguage.defaultForSystem(preferredLanguages: []), .en)
        },
        TestCase(name: "LocalizationTests.allStringsTranslatedBetweenEnAndRu") {
            let en = L10n(locale: .en)
            let ru = L10n(locale: .ru)

            let pairs: [(String, String, String)] = [
                ("menuLoading", en.menuLoading, ru.menuLoading),
                ("menuSetupPermissions", en.menuSetupPermissions, ru.menuSetupPermissions),
                ("menuReloadModels", en.menuReloadModels, ru.menuReloadModels),
                ("menuDictationLanguage", en.menuDictationLanguage, ru.menuDictationLanguage),
                ("menuHotkey", en.menuHotkey, ru.menuHotkey),
                ("menuInterfaceLanguage", en.menuInterfaceLanguage, ru.menuInterfaceLanguage),
                ("menuMuteWhileRecording", en.menuMuteWhileRecording, ru.menuMuteWhileRecording),
                ("menuLaunchAtLogin", en.menuLaunchAtLogin, ru.menuLaunchAtLogin),
                ("menuCheckForUpdates", en.menuCheckForUpdates, ru.menuCheckForUpdates),
                ("menuStarOnGitHub", en.menuStarOnGitHub, ru.menuStarOnGitHub),
                ("menuQuit", en.menuQuit, ru.menuQuit),
                ("appLanguageAuto", en.appLanguageOption(.auto), ru.appLanguageOption(.auto)),
                ("appLanguageShortAuto", en.appLanguageShort(.auto), ru.appLanguageShort(.auto)),
                ("statusReadyTitle", en.statusReadyTitle, ru.statusReadyTitle),
                ("statusReadySubtitle", en.statusReadySubtitle(trigger: .rightCommand, language: .en), ru.statusReadySubtitle(trigger: .rightCommand, language: .en)),
                ("statusNeedsAccessibility", en.statusNeedsAccessibility, ru.statusNeedsAccessibility),
                ("statusNeedsMicrophone", en.statusNeedsMicrophone, ru.statusNeedsMicrophone),
                ("statusPermissionsHint", en.statusPermissionsHint, ru.statusPermissionsHint),
                ("statusRecording", en.statusRecording(language: .ru), ru.statusRecording(language: .ru)),
                ("statusFinalizing", en.statusFinalizing, ru.statusFinalizing),
                ("statusErrorMissing", en.statusError(.missingModelFile("en-ru-uk.tzf")), ru.statusError(.missingModelFile("en-ru-uk.tzf"))),
                ("statusErrorLoad", en.statusError(.modelLoadFailed("corrupt")), ru.statusError(.modelLoadFailed("corrupt"))),
                ("statusErrorUnexpected", en.statusError(.unexpected("boom")), ru.statusError(.unexpected("boom"))),
                ("onboardingWindowTitle", en.onboardingWindowTitle, ru.onboardingWindowTitle),
                ("onboardingTitle", en.onboardingTitle, ru.onboardingTitle),
                ("onboardingSubtitle", en.onboardingSubtitle, ru.onboardingSubtitle),
                ("onboardingMicTitle", en.onboardingMicTitle, ru.onboardingMicTitle),
                ("onboardingMicDescription", en.onboardingMicDescription, ru.onboardingMicDescription),
                ("onboardingAccessibilityTitle", en.onboardingAccessibilityTitle, ru.onboardingAccessibilityTitle),
                ("onboardingAccessibilityDescription", en.onboardingAccessibilityDescription, ru.onboardingAccessibilityDescription),
                ("onboardingAction(false)", en.onboardingActionButton(granted: false), ru.onboardingActionButton(granted: false)),
                ("onboardingAction(true)", en.onboardingActionButton(granted: true), ru.onboardingActionButton(granted: true)),
                ("onboardingMicButton(notDetermined)", en.onboardingMicButton(state: .notDetermined), ru.onboardingMicButton(state: .notDetermined)),
                ("onboardingMicButton(denied)", en.onboardingMicButton(state: .denied), ru.onboardingMicButton(state: .denied)),
                ("onboardingMicButton(granted)", en.onboardingMicButton(state: .granted), ru.onboardingMicButton(state: .granted)),
                ("onboardingFooter", en.onboardingFooter, ru.onboardingFooter),
                ("onboardingStarButton", en.onboardingStarButton, ru.onboardingStarButton)
            ]

            for (key, enVal, ruVal) in pairs {
                try expect(!enVal.isEmpty, "\(key) EN is empty")
                try expect(!ruVal.isEmpty, "\(key) RU is empty")
                try expect(enVal != ruVal, "\(key) EN and RU must differ")
            }

            // Native language names stay recognizable regardless of current UI locale
            try expectEqual(en.appLanguageOption(.en), "English")
            try expectEqual(ru.appLanguageOption(.en), "English")
            try expectEqual(en.appLanguageOption(.ru), "Русский")
            try expectEqual(ru.appLanguageOption(.ru), "Русский")

            for preset in HotkeyTrigger.allCases {
                let enName = preset.displayName(for: .en)
                let ruName = preset.displayName(for: .ru)
                try expect(!enName.isEmpty && !ruName.isEmpty && enName != ruName, "HotkeyTrigger.\(preset) localized")
            }
        }
    ]
}
