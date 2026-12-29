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
    private let onCheckForUpdates: () -> Void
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
        onCheckForUpdates: @escaping () -> Void,
        onQuit: @escaping () -> Void
    ) {
        self.onOpenOnboarding = onOpenOnboarding
        self.onReload = onReload
        self.onSelectLanguage = onSelectLanguage
        self.onSelectTrigger = onSelectTrigger
        self.onToggleMuteWhileRecording = onToggleMuteWhileRecording
        self.onCheckForUpdates = onCheckForUpdates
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

        let updateItem = NSMenuItem(title: "Проверить обновления...", action: #selector(handleCheckForUpdates), keyEquivalent: "")
        updateItem.target = self
        menu.addItem(updateItem)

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

        let iconImage: NSImage?
        switch state {
        case .loading:
            iconImage = Self.sfSymbol("ellipsis.circle")
            statusMenuItem.title = "Загрузка моделей..."
            reloadMenuItem.isHidden = true
        case .ready:
            if !hasAccessibility {
                iconImage = Self.sfSymbol("exclamationmark.triangle")
                statusMenuItem.title = "Нужен Универсальный доступ"
            } else if !hasMicrophone {
                iconImage = Self.sfSymbol("exclamationmark.triangle")
                statusMenuItem.title = "Нужен доступ к микрофону"
            } else {
                iconImage = Self.waveformMenuIcon(accentCenter: false)
                statusMenuItem.title = "Готов — удерживай \(trigger.displayName) (\(language.hudBadge))"
            }
            reloadMenuItem.isHidden = true
        case .recording:
            iconImage = Self.waveformMenuIcon(accentCenter: true)
            statusMenuItem.title = "Запись речи (\(language.hudBadge))..."
            reloadMenuItem.isHidden = true
        case .finalizing:
            iconImage = Self.sfSymbol("ellipsis.circle")
            statusMenuItem.title = "Распознавание..."
            reloadMenuItem.isHidden = true
        case .error(let msg):
            iconImage = Self.sfSymbol("exclamationmark.triangle")
            statusMenuItem.title = "Ошибка: \(msg)"
            reloadMenuItem.isHidden = false
        }

        if let button = statusItem.button {
            button.image = iconImage
        }
    }

    private static func sfSymbol(_ name: String) -> NSImage? {
        let img = NSImage(systemSymbolName: name, accessibilityDescription: "Dictor")
        img?.isTemplate = true
        return img
    }

    private static func waveformMenuIcon(accentCenter: Bool) -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let img = NSImage(size: size, flipped: false) { rect in
            let heights: [CGFloat] = [5.0, 9.5, 13.5, 8.5, 4.5]
            let barW: CGFloat = 2.0
            let gap: CGFloat = 1.6
            let totalW = CGFloat(heights.count) * barW + CGFloat(heights.count - 1) * gap
            let startX = (rect.width - totalW) / 2.0

            for (i, h) in heights.enumerated() {
                let x = startX + CGFloat(i) * (barW + gap)
                let y = (rect.height - h) / 2.0
                let path = NSBezierPath(roundedRect: NSRect(x: x, y: y, width: barW, height: h), xRadius: barW / 2, yRadius: barW / 2)
                if accentCenter && i == 2 {
                    NSColor(calibratedRed: 1.0, green: 0.27, blue: 0.23, alpha: 1.0).setFill()
                } else {
                    NSColor.labelColor.setFill()
                }
                path.fill()
            }
            return true
        }
        img.isTemplate = !accentCenter
        return img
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

    @objc private func handleCheckForUpdates() {
        onCheckForUpdates()
    }

    @objc private func handleQuit() {
        onQuit()
    }

    private func updateLaunchAtLoginCheckmark() {
        launchAtLoginMenuItem.state = (SMAppService.mainApp.status == .enabled) ? .on : .off
    }
}
