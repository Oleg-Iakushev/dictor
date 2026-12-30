import Foundation

public enum AppLocale: String, CaseIterable, Equatable, Sendable {
    case en
    case ru
}

public enum AppLanguagePreference: String, CaseIterable, Equatable, Sendable {
    case auto
    case en
    case ru

    public func resolved(preferredLanguages: [String] = Locale.preferredLanguages) -> AppLocale {
        switch self {
        case .en:
            return .en
        case .ru:
            return .ru
        case .auto:
            guard let first = preferredLanguages.first?.lowercased() else {
                return .en
            }
            if first == "ru" || first.hasPrefix("ru-") || first.hasPrefix("ru_") {
                return .ru
            }
            return .en
        }
    }
}

public struct L10n: Equatable, Sendable {
    public let locale: AppLocale

    public init(locale: AppLocale) {
        self.locale = locale
    }

    public static func resolved(
        preference: AppLanguagePreference,
        preferredLanguages: [String] = Locale.preferredLanguages
    ) -> L10n {
        L10n(locale: preference.resolved(preferredLanguages: preferredLanguages))
    }

    // MARK: - Menu Bar

    public var menuLoading: String {
        switch locale {
        case .ru: return "Загрузка моделей..."
        case .en: return "Loading models..."
        }
    }

    public var menuSetupPermissions: String {
        switch locale {
        case .ru: return "Настроить разрешения..."
        case .en: return "Set Up Permissions..."
        }
    }

    public var menuReloadModels: String {
        switch locale {
        case .ru: return "Перезагрузить модели"
        case .en: return "Reload Models"
        }
    }

    public var menuDictationLanguage: String {
        switch locale {
        case .ru: return "Язык диктовки"
        case .en: return "Dictation Language"
        }
    }

    public var menuHotkey: String {
        switch locale {
        case .ru: return "Клавиша записи"
        case .en: return "Push-to-Talk Key"
        }
    }

    public var menuInterfaceLanguage: String {
        switch locale {
        case .ru: return "Язык интерфейса"
        case .en: return "Interface Language"
        }
    }

    public var menuMuteWhileRecording: String {
        switch locale {
        case .ru: return "Глушить звук при записи"
        case .en: return "Mute Audio While Recording"
        }
    }

    public var menuLaunchAtLogin: String {
        switch locale {
        case .ru: return "Запускать при входе"
        case .en: return "Launch at Login"
        }
    }

    public var menuCheckForUpdates: String {
        switch locale {
        case .ru: return "Проверить обновления..."
        case .en: return "Check for Updates..."
        }
    }

    public var menuStarOnGitHub: String {
        switch locale {
        case .ru: return "Поставить звезду на GitHub"
        case .en: return "Star on GitHub"
        }
    }

    public var menuQuit: String {
        switch locale {
        case .ru: return "Выход"
        case .en: return "Quit"
        }
    }

    public func appLanguageOption(_ preference: AppLanguagePreference) -> String {
        switch preference {
        case .auto:
            switch locale {
            case .ru: return "Авто (Система)"
            case .en: return "Auto (System)"
            }
        case .en:
            return "English"
        case .ru:
            return "Русский"
        }
    }

    public func appLanguageShort(_ preference: AppLanguagePreference) -> String {
        switch preference {
        case .auto:
            switch locale {
            case .ru: return "Авто"
            case .en: return "Auto"
            }
        case .en:
            return "EN"
        case .ru:
            return "RU"
        }
    }

    // MARK: - Status Header

    public var statusReadyTitle: String {
        switch locale {
        case .ru: return "Готов к диктовке"
        case .en: return "Ready to dictate"
        }
    }

    public func statusReadySubtitle(trigger: HotkeyTrigger, language: DictorLanguage) -> String {
        let keyName = trigger.displayName(for: locale)
        switch locale {
        case .ru: return "Удерживай \(keyName) · \(language.hudBadge)"
        case .en: return "Hold \(keyName) · \(language.hudBadge)"
        }
    }

    public var statusNeedsAccessibility: String {
        switch locale {
        case .ru: return "Нужен Универсальный доступ"
        case .en: return "Accessibility Required"
        }
    }

    public var statusNeedsMicrophone: String {
        switch locale {
        case .ru: return "Нужен доступ к микрофону"
        case .en: return "Microphone Required"
        }
    }

    public var statusPermissionsHint: String {
        switch locale {
        case .ru: return "Открой «Настроить разрешения…»"
        case .en: return "Open “Set Up Permissions…”"
        }
    }

    public func statusRecording(language: DictorLanguage) -> String {
        switch locale {
        case .ru: return "Запись речи (\(language.hudBadge))..."
        case .en: return "Listening (\(language.hudBadge))..."
        }
    }

    public var statusFinalizing: String {
        switch locale {
        case .ru: return "Распознавание..."
        case .en: return "Transcribing..."
        }
    }

    public func errorMessage(_ error: DictorError) -> String {
        switch (error, locale) {
        case (.missingModelFile(let name), .ru):
            return "Не найден файл модели: \(name)"
        case (.missingModelFile(let name), .en):
            return "Missing model file: \(name)"
        case (.modelLoadFailed(let reason), .ru):
            return "Не удалось загрузить модель: \(reason)"
        case (.modelLoadFailed(let reason), .en):
            return "Failed to load model: \(reason)"
        case (.unexpected(let message), .ru):
            return message
        case (.unexpected(let message), .en):
            return message
        }
    }

    public func statusError(_ error: DictorError) -> String {
        let message = errorMessage(error)
        switch locale {
        case .ru: return "Ошибка: \(message)"
        case .en: return "Error: \(message)"
        }
    }

    // MARK: - Onboarding Window

    public var onboardingWindowTitle: String {
        switch locale {
        case .ru: return "Настройка Dictor"
        case .en: return "Dictor Setup"
        }
    }

    public var onboardingTitle: String {
        switch locale {
        case .ru: return "Два шага для старта Dictor"
        case .en: return "Two steps to start Dictor"
        }
    }

    public var onboardingSubtitle: String {
        switch locale {
        case .ru: return "100% локально на твоём Mac. Никаких облаков и телеметрии."
        case .en: return "100% local on your Mac. Zero cloud, zero telemetry."
        }
    }

    public var onboardingMicTitle: String {
        switch locale {
        case .ru: return "1. Доступ к микрофону"
        case .en: return "1. Microphone Access"
        }
    }

    public var onboardingMicDescription: String {
        switch locale {
        case .ru: return "Включается только пока зажата клавиша"
        case .en: return "Active only while holding the key"
        }
    }

    public var onboardingAccessibilityTitle: String {
        switch locale {
        case .ru: return "2. Универсальный доступ"
        case .en: return "2. Accessibility Access"
        }
    }

    public var onboardingAccessibilityDescription: String {
        switch locale {
        case .ru: return "Для клавиши записи и вставки текста"
        case .en: return "For global hotkey and text insertion"
        }
    }

    public func onboardingMicButton(state: MicPermissionState) -> String {
        switch (state, locale) {
        case (.notDetermined, .ru): return "Разрешить"
        case (.notDetermined, .en): return "Allow"
        case (.denied, .ru): return "Открыть"
        case (.denied, .en): return "Open"
        case (.granted, .ru): return "Выдан"
        case (.granted, .en): return "Granted"
        }
    }

    public func onboardingActionButton(granted: Bool) -> String {
        switch locale {
        case .ru: return granted ? "Выдан" : "Открыть"
        case .en: return granted ? "Granted" : "Open"
        }
    }

    public var onboardingFooter: String {
        switch locale {
        case .ru: return "Окно закроется автоматически"
        case .en: return "This window closes automatically"
        }
    }

    public var onboardingStarButton: String {
        switch locale {
        case .ru: return "Звезда на GitHub"
        case .en: return "Star on GitHub"
        }
    }
}
