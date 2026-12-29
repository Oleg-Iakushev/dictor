import AppKit
import DictorCore
import ServiceManagement

@MainActor
final class MenuBarController: NSObject {
    private let statusItem: NSStatusItem
    private let statusMenuItem = NSMenuItem(title: "Загрузка моделей...", action: nil, keyEquivalent: "")
    private let setupMenuItem: NSMenuItem
    private let reloadMenuItem: NSMenuItem
    private let muteWhileRecordingMenuItem: NSMenuItem
    private let launchAtLoginMenuItem: NSMenuItem
    private var languageItems: [DictorLanguage: NSMenuItem] = [:]
    private var triggerItems: [HotkeyTrigger: NSMenuItem] = [:]

    private let onOpenOnboarding: () -> Void
    private let onReload: () -> Void
    private let onSelectLanguage: (DictorLanguage) -> Void
    private let onSelectTrigger: (HotkeyTrigger) -> Void
    private let onToggleMuteWhileRecording: (Bool) -> Void
    private let onQuit: () -> Void

    init(
        language: DictorLanguage,
        trigger: HotkeyTrigger,
        muteWhileRecording: Bool,
        onOpenOnboarding: @escaping () -> Void,
        onReload: @escaping () -> Void,
        onSelectLanguage: @escaping (DictorLanguage) -> Void,
        onSelectTrigger: @escaping (HotkeyTrigger) -> Void,
        onToggleMuteWhileRecording: @escaping (Bool) -> Void,
        onQuit: @escaping () -> Void
    ) {
        self.onOpenOnboarding = onOpenOnboarding
        self.onReload = onReload
        self.onSelectLanguage = onSelectLanguage
        self.onSelectTrigger = onSelectTrigger
        self.onToggleMuteWhileRecording = onToggleMuteWhileRecording
        self.onQuit = onQuit

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

        setupMenuItem = NSMenuItem(title: "Настроить разрешения...", action: nil, keyEquivalent: "")
        reloadMenuItem = NSMenuItem(title: "Перезагрузить модели", action: nil, keyEquivalent: "r")
        muteWhileRecordingMenuItem = NSMenuItem(title: "Глушить звук при записи", action: nil, keyEquivalent: "")
        launchAtLoginMenuItem = NSMenuItem(title: "Запускать при входе", action: nil, keyEquivalent: "")

        super.init()

        setupMenuItem.target = self
        setupMenuItem.action = #selector(openSetup)
        reloadMenuItem.target = self
        reloadMenuItem.action = #selector(handleReload)
        muteWhileRecordingMenuItem.target = self
        muteWhileRecordingMenuItem.action = #selector(toggleMuteWhileRecording)
        muteWhileRecordingMenuItem.state = muteWhileRecording ? .on : .off
        launchAtLoginMenuItem.target = self
        launchAtLoginMenuItem.action = #selector(toggleLaunchAtLogin)

        let menu = NSMenu()
        statusMenuItem.isEnabled = false
        menu.addItem(statusMenuItem)
        menu.addItem(setupMenuItem)
        menu.addItem(reloadMenuItem)
        menu.addItem(.separator())

        // Language submenu
        let langParent = NSMenuItem(title: "Язык диктовки", action: nil, keyEquivalent: "")
        let langMenu = NSMenu()
        for lang in DictorLanguage.allCases {
            let item = NSMenuItem(title: "\(lang.displayName) (\(lang.hudBadge))", action: #selector(selectLanguage(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = lang.rawValue
            item.state = (lang == language) ? .on : .off
            langMenu.addItem(item)
            languageItems[lang] = item
        }
        langParent.submenu = langMenu
        menu.addItem(langParent)

        // Hotkey preset submenu
        let hotkeyParent = NSMenuItem(title: "Клавиша записи", action: nil, keyEquivalent: "")
        let hotkeyMenu = NSMenu()
        for preset in HotkeyTrigger.allCases {
            let item = NSMenuItem(title: preset.displayName, action: #selector(selectTrigger(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = preset.rawValue
            item.state = (preset == trigger) ? .on : .off
            hotkeyMenu.addItem(item)
            triggerItems[preset] = item
        }
        hotkeyParent.submenu = hotkeyMenu
        menu.addItem(hotkeyParent)

        menu.addItem(.separator())
        menu.addItem(muteWhileRecordingMenuItem)
        menu.addItem(launchAtLoginMenuItem)
        menu.addItem(.separator())

        let starItem = NSMenuItem(title: "⭐ Поставить звезду на GitHub", action: #selector(openGitHub), keyEquivalent: "")
        starItem.target = self
        menu.addItem(starItem)

        let quitItem = NSMenuItem(title: "Выход", action: #selector(handleQuit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
        updateLaunchAtLoginCheckmark()
        update(
            state: .loading,
            language: language,
            trigger: trigger,
            hasAccessibility: Permissions.isAccessibilityTrusted(),
            hasMicrophone: Permissions.microphoneStatus() == .authorized
        )
    }

    func update(
        state: DictationState,
        language: DictorLanguage,
        trigger: HotkeyTrigger,
        hasAccessibility: Bool,
        hasMicrophone: Bool
    ) {
        setupMenuItem.isHidden = (hasAccessibility && hasMicrophone)

        let symbolName: String
        switch state {
        case .loading:
            symbolName = "ellipsis.circle"
            statusMenuItem.title = "Загрузка моделей..."
            reloadMenuItem.isHidden = true
        case .ready:
            if !hasAccessibility {
                symbolName = "exclamationmark.triangle"
                statusMenuItem.title = "Нужен Универсальный доступ"
            } else if !hasMicrophone {
                symbolName = "exclamationmark.triangle"
                statusMenuItem.title = "Нужен доступ к микрофону"
            } else {
                symbolName = "mic"
                statusMenuItem.title = "Готов — удерживай \(trigger.displayName) (\(language.hudBadge))"
            }
            reloadMenuItem.isHidden = true
        case .recording:
            symbolName = "mic.fill"
            statusMenuItem.title = "Запись речи (\(language.hudBadge))..."
            reloadMenuItem.isHidden = true
        case .finalizing:
            symbolName = "ellipsis.circle"
            statusMenuItem.title = "Распознавание..."
            reloadMenuItem.isHidden = true
        case .error(let msg):
            symbolName = "exclamationmark.triangle"
            statusMenuItem.title = "Ошибка: \(msg)"
            reloadMenuItem.isHidden = false
        }

        if let button = statusItem.button {
            let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: "Dictor")
            image?.isTemplate = true
            button.image = image
        }
    }

    @objc private func openSetup() {
        onOpenOnboarding()
    }

    @objc private func handleReload() {
        onReload()
    }

    @objc private func selectLanguage(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let lang = DictorLanguage(rawValue: raw) else { return }
        for (l, item) in languageItems {
            item.state = (l == lang) ? .on : .off
        }
        onSelectLanguage(lang)
    }

    @objc private func selectTrigger(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let trigger = HotkeyTrigger(rawValue: raw) else { return }
        for (t, item) in triggerItems {
            item.state = (t == trigger) ? .on : .off
        }
        onSelectTrigger(trigger)
    }

    @objc private func toggleMuteWhileRecording() {
        let next = (muteWhileRecordingMenuItem.state != .on)
        muteWhileRecordingMenuItem.state = next ? .on : .off
        onToggleMuteWhileRecording(next)
    }

    @objc private func toggleLaunchAtLogin() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled {
                try service.unregister()
            } else {
                try service.register()
            }
        } catch {
            // Non-fatal when running unpackaged debug binary
        }
        updateLaunchAtLoginCheckmark()
    }

    @objc private func openGitHub() {
        NSWorkspace.shared.open(OnboardingWindowController.repoURL)
    }

    @objc private func handleQuit() {
        onQuit()
    }

    private func updateLaunchAtLoginCheckmark() {
        launchAtLoginMenuItem.state = (SMAppService.mainApp.status == .enabled) ? .on : .off
    }
}
