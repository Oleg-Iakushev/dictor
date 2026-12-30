import AppKit
import DictorCore
import ServiceManagement

@MainActor
final class MenuBarController: NSObject, NSMenuDelegate {
    private let statusItem: NSStatusItem
    private let statusMenuItem: NSMenuItem
    private let setupMenuItem: NSMenuItem
    private let reloadMenuItem: NSMenuItem
    private let langParentMenuItem: NSMenuItem
    private let hotkeyParentMenuItem: NSMenuItem
    private let uiLangParentMenuItem: NSMenuItem
    private let muteWhileRecordingMenuItem: NSMenuItem
    private let launchAtLoginMenuItem: NSMenuItem
    private let updateMenuItem: NSMenuItem
    private let starMenuItem: NSMenuItem
    private let quitMenuItem: NSMenuItem
    private var languageItems: [DictorLanguage: NSMenuItem] = [:]
    private var triggerItems: [HotkeyTrigger: NSMenuItem] = [:]
    private var uiLanguageItems: [AppLanguagePreference: NSMenuItem] = [:]

    private var l10n: L10n
    private let onMenuWillOpen: () -> Void
    private let onOpenOnboarding: () -> Void
    private let onReload: () -> Void
    private let onSelectLanguage: (DictorLanguage) -> Void
    private let onSelectTrigger: (HotkeyTrigger) -> Void
    private let onSelectAppLanguage: (AppLanguagePreference) -> Void
    private let onToggleMuteWhileRecording: (Bool) -> Void
    private let onCheckForUpdates: () -> Void
    private let onQuit: () -> Void

    init(
        l10n: L10n,
        appLanguage: AppLanguagePreference,
        language: DictorLanguage,
        trigger: HotkeyTrigger,
        muteWhileRecording: Bool,
        onMenuWillOpen: @escaping () -> Void,
        onOpenOnboarding: @escaping () -> Void,
        onReload: @escaping () -> Void,
        onSelectLanguage: @escaping (DictorLanguage) -> Void,
        onSelectTrigger: @escaping (HotkeyTrigger) -> Void,
        onSelectAppLanguage: @escaping (AppLanguagePreference) -> Void,
        onToggleMuteWhileRecording: @escaping (Bool) -> Void,
        onCheckForUpdates: @escaping () -> Void,
        onQuit: @escaping () -> Void
    ) {
        self.l10n = l10n
        self.onMenuWillOpen = onMenuWillOpen
        self.onOpenOnboarding = onOpenOnboarding
        self.onReload = onReload
        self.onSelectLanguage = onSelectLanguage
        self.onSelectTrigger = onSelectTrigger
        self.onSelectAppLanguage = onSelectAppLanguage
        self.onToggleMuteWhileRecording = onToggleMuteWhileRecording
        self.onCheckForUpdates = onCheckForUpdates
        self.onQuit = onQuit

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

        statusMenuItem = NSMenuItem(title: l10n.menuLoading, action: nil, keyEquivalent: "")
        setupMenuItem = NSMenuItem(title: l10n.menuSetupPermissions, action: nil, keyEquivalent: "")
        reloadMenuItem = NSMenuItem(title: l10n.menuReloadModels, action: nil, keyEquivalent: "r")
        langParentMenuItem = NSMenuItem(title: l10n.menuDictationLanguage, action: nil, keyEquivalent: "")
        hotkeyParentMenuItem = NSMenuItem(title: l10n.menuHotkey, action: nil, keyEquivalent: "")
        uiLangParentMenuItem = NSMenuItem(title: l10n.menuInterfaceLanguage, action: nil, keyEquivalent: "")
        muteWhileRecordingMenuItem = NSMenuItem(title: l10n.menuMuteWhileRecording, action: nil, keyEquivalent: "")
        launchAtLoginMenuItem = NSMenuItem(title: l10n.menuLaunchAtLogin, action: nil, keyEquivalent: "")
        updateMenuItem = NSMenuItem(title: l10n.menuCheckForUpdates, action: nil, keyEquivalent: "")
        starMenuItem = NSMenuItem(title: l10n.menuStarOnGitHub, action: nil, keyEquivalent: "")
        quitMenuItem = NSMenuItem(title: l10n.menuQuit, action: nil, keyEquivalent: "q")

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
        updateMenuItem.target = self
        updateMenuItem.action = #selector(handleCheckForUpdates)
        starMenuItem.target = self
        starMenuItem.action = #selector(openGitHub)
        quitMenuItem.target = self
        quitMenuItem.action = #selector(handleQuit)

        let menu = NSMenu()
        menu.delegate = self
        statusMenuItem.isEnabled = false
        menu.addItem(statusMenuItem)
        menu.addItem(setupMenuItem)
        menu.addItem(reloadMenuItem)
        menu.addItem(.separator())

        // Dictation language submenu
        let langMenu = NSMenu()
        for lang in DictorLanguage.allCases {
            let item = NSMenuItem(title: "\(lang.displayName) (\(lang.hudBadge))", action: #selector(selectLanguage(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = lang.rawValue
            item.state = (lang == language) ? .on : .off
            langMenu.addItem(item)
            languageItems[lang] = item
        }
        langParentMenuItem.submenu = langMenu
        menu.addItem(langParentMenuItem)

        // Hotkey preset submenu
        let hotkeyMenu = NSMenu()
        for preset in HotkeyTrigger.allCases {
            let item = NSMenuItem(title: preset.displayName(for: l10n.locale), action: #selector(selectTrigger(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = preset.rawValue
            item.state = (preset == trigger) ? .on : .off
            hotkeyMenu.addItem(item)
            triggerItems[preset] = item
        }
        hotkeyParentMenuItem.submenu = hotkeyMenu
        menu.addItem(hotkeyParentMenuItem)

        // Interface language submenu
        let uiLangMenu = NSMenu()
        for pref in AppLanguagePreference.allCases {
            let item = NSMenuItem(title: l10n.appLanguageOption(pref), action: #selector(selectAppLanguage(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = pref.rawValue
            item.state = (pref == appLanguage) ? .on : .off
            uiLangMenu.addItem(item)
            uiLanguageItems[pref] = item
        }
        uiLangParentMenuItem.submenu = uiLangMenu
        menu.addItem(uiLangParentMenuItem)

        menu.addItem(.separator())
        menu.addItem(muteWhileRecordingMenuItem)
        menu.addItem(launchAtLoginMenuItem)
        menu.addItem(.separator())
        menu.addItem(updateMenuItem)
        menu.addItem(starMenuItem)
        menu.addItem(quitMenuItem)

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

    func apply(l10n: L10n, appLanguage: AppLanguagePreference) {
        self.l10n = l10n
        setupMenuItem.title = l10n.menuSetupPermissions
        reloadMenuItem.title = l10n.menuReloadModels
        langParentMenuItem.title = l10n.menuDictationLanguage
        hotkeyParentMenuItem.title = l10n.menuHotkey
        uiLangParentMenuItem.title = l10n.menuInterfaceLanguage
        muteWhileRecordingMenuItem.title = l10n.menuMuteWhileRecording
        launchAtLoginMenuItem.title = l10n.menuLaunchAtLogin
        updateMenuItem.title = l10n.menuCheckForUpdates
        starMenuItem.title = l10n.menuStarOnGitHub
        quitMenuItem.title = l10n.menuQuit

        for (preset, item) in triggerItems {
            item.title = preset.displayName(for: l10n.locale)
        }
        for (pref, item) in uiLanguageItems {
            item.title = l10n.appLanguageOption(pref)
            item.state = (pref == appLanguage) ? .on : .off
        }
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
            statusMenuItem.title = l10n.menuLoading
            reloadMenuItem.isHidden = true
        case .ready:
            if !hasAccessibility {
                iconImage = Self.sfSymbol("exclamationmark.triangle")
                statusMenuItem.title = l10n.statusNeedsAccessibility
            } else if !hasMicrophone {
                iconImage = Self.sfSymbol("exclamationmark.triangle")
                statusMenuItem.title = l10n.statusNeedsMicrophone
            } else {
                iconImage = Self.waveformMenuIcon(accentCenter: false)
                statusMenuItem.title = l10n.statusReady(trigger: trigger, language: language)
            }
            reloadMenuItem.isHidden = true
        case .recording:
            iconImage = Self.waveformMenuIcon(accentCenter: true)
            statusMenuItem.title = l10n.statusRecording(language: language)
            reloadMenuItem.isHidden = true
        case .finalizing:
            iconImage = Self.sfSymbol("ellipsis.circle")
            statusMenuItem.title = l10n.statusFinalizing
            reloadMenuItem.isHidden = true
        case .error(let err):
            iconImage = Self.sfSymbol("exclamationmark.triangle")
            statusMenuItem.title = l10n.statusError(err)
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

    @objc private func selectAppLanguage(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let pref = AppLanguagePreference(rawValue: raw) else { return }
        onSelectAppLanguage(pref)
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

    func menuWillOpen(_ menu: NSMenu) {
        updateLaunchAtLoginCheckmark()
        onMenuWillOpen()
    }

    private func updateLaunchAtLoginCheckmark() {
        launchAtLoginMenuItem.state = (SMAppService.mainApp.status == .enabled) ? .on : .off
    }
}
