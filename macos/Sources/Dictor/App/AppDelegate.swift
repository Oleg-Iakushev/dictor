import AppKit
import DictorCore
import Sparkle

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private static let muteKey = "muteWhileRecording"
    private static let languageKey = "dictorLanguage"
    private static let triggerKey = "hotkeyTrigger"
    private static let appLanguageKey = "appLanguage"
    private static let buildFingerprintKey = "lastLaunchedBuildFingerprint"

    private let controller = DictationController()
    private var appLanguage: AppLanguagePreference = .auto
    private var l10n: L10n = L10n.resolved(preference: .auto)
    private var updaterController: SPUStandardUpdaterController?
    private var menuBar: MenuBarController?
    private var hud: RecordingHUD?
    private var onboarding: OnboardingWindowController?
    private var permissionTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        if Bundle.main.bundleURL.pathExtension == "app" {
            updaterController = SPUStandardUpdaterController(
                startingUpdater: true,
                updaterDelegate: nil,
                userDriverDelegate: nil
            )
        }

        let defaults = UserDefaults.standard
        let muteEnabled = defaults.object(forKey: Self.muteKey) as? Bool ?? true
        let language = defaults.string(forKey: Self.languageKey).flatMap(DictorLanguage.init) ?? DictorLanguage.defaultForSystem()
        let trigger = defaults.string(forKey: Self.triggerKey).flatMap(HotkeyTrigger.init) ?? .rightCommand
        let savedAppLang = defaults.string(forKey: Self.appLanguageKey).flatMap(AppLanguagePreference.init) ?? .auto
        self.appLanguage = savedAppLang
        self.l10n = L10n.resolved(preference: savedAppLang)

        controller.muteWhileRecording = muteEnabled
        controller.language = language
        controller.hotkeyTrigger = trigger

        let hud = RecordingHUD()
        self.hud = hud

        let onboarding = OnboardingWindowController(l10n: l10n)
        self.onboarding = onboarding

        let menuBar = MenuBarController(
            l10n: l10n,
            appLanguage: savedAppLang,
            language: language,
            trigger: trigger,
            muteWhileRecording: muteEnabled,
            onOpenOnboarding: { [weak self] in
                self?.refreshPermissionsUI(showOnboardingIfMissing: true)
            },
            onReload: { [weak self] in self?.controller.reloadModels() },
            onSelectLanguage: { [weak self] lang in
                UserDefaults.standard.set(lang.rawValue, forKey: Self.languageKey)
                self?.controller.language = lang
                self?.refreshPermissionsUI(showOnboardingIfMissing: false)
            },
            onSelectTrigger: { [weak self] newTrigger in
                UserDefaults.standard.set(newTrigger.rawValue, forKey: Self.triggerKey)
                self?.controller.hotkeyTrigger = newTrigger
                self?.refreshPermissionsUI(showOnboardingIfMissing: false)
            },
            onSelectAppLanguage: { [weak self] pref in
                guard let self else { return }
                UserDefaults.standard.set(pref.rawValue, forKey: Self.appLanguageKey)
                self.appLanguage = pref
                let updated = L10n.resolved(preference: pref)
                self.l10n = updated
                self.menuBar?.apply(l10n: updated, appLanguage: pref)
                self.onboarding?.apply(l10n: updated)
                self.refreshPermissionsUI(showOnboardingIfMissing: false)
            },
            onToggleMuteWhileRecording: { [weak self] enabled in
                UserDefaults.standard.set(enabled, forKey: Self.muteKey)
                self?.controller.muteWhileRecording = enabled
            },
            onCheckForUpdates: { [weak self] in
                NSApplication.shared.activate(ignoringOtherApps: true)
                self?.updaterController?.checkForUpdates(nil)
            },
            onQuit: { NSApplication.shared.terminate(nil) }
        )
        self.menuBar = menuBar

        controller.onStateChange = { [weak self] state in
            guard let self else { return }
            self.hud?.update(state: state, language: self.controller.language)
            self.refreshPermissionsUI(showOnboardingIfMissing: false)
        }
        controller.onAudioLevel = { [weak self] level in
            self?.hud?.updateLevel(level)
        }

        resetStaleTCCIfUpdated(defaults: defaults)

        if Permissions.microphoneStatus() == .notDetermined {
            Task { @MainActor [weak self] in
                _ = await Permissions.requestMicrophone()
                self?.refreshPermissionsUI(showOnboardingIfMissing: false)
            }
        }

        let hasAX = Permissions.isAccessibilityTrusted(prompt: true)
        let hasMic = Permissions.microphoneStatus() == .authorized
        controller.start()
        refreshPermissionsUI(showOnboardingIfMissing: !hasAX || !hasMic)

        if !hasAX || !controller.hotkeyActive || !hasMic {
            startPermissionPolling()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        permissionTimer?.invalidate()
        permissionTimer = nil
        controller.stop()
    }

    private func resetStaleTCCIfUpdated(defaults: UserDefaults) {
        guard Bundle.main.bundleURL.pathExtension == "app",
              let bundleID = Bundle.main.bundleIdentifier, !bundleID.isEmpty else {
            return
        }

        let previousFingerprint = defaults.string(forKey: Self.buildFingerprintKey)
        let hasPriorLaunch =
            defaults.object(forKey: Self.languageKey) != nil
            || defaults.object(forKey: Self.triggerKey) != nil
            || defaults.object(forKey: Self.muteKey) != nil
            || defaults.object(forKey: "SUHasLaunchedBefore") != nil
        let currentFingerprint = Permissions.currentBuildFingerprint()

        let decision = Permissions.decideStaleTCCReset(
            previousFingerprint: previousFingerprint,
            hasPriorAppLaunch: hasPriorLaunch,
            currentFingerprint: currentFingerprint,
            hasAccessibility: Permissions.isAccessibilityTrusted(prompt: false),
            microphoneStatus: Permissions.microphoneStatus()
        )

        defaults.set(currentFingerprint, forKey: Self.buildFingerprintKey)

        if decision.resetAccessibility {
            Permissions.resetTCC(service: "Accessibility", bundleIdentifier: bundleID)
        }
        if decision.resetMicrophone {
            Permissions.resetTCC(service: "Microphone", bundleIdentifier: bundleID)
        }
    }

    private func refreshPermissionsUI(showOnboardingIfMissing: Bool) {
        let hasAX = Permissions.isAccessibilityTrusted(prompt: false)
        let hasMic = Permissions.microphoneStatus() == .authorized
        menuBar?.update(
            state: controller.state,
            language: controller.language,
            trigger: controller.hotkeyTrigger,
            hasAccessibility: hasAX,
            hasMicrophone: hasMic
        )
        onboarding?.update(hasMicrophone: hasMic, hasAccessibility: hasAX)
        if showOnboardingIfMissing && (!hasAX || !hasMic) {
            onboarding?.show()
        }
    }

    private func startPermissionPolling() {
        permissionTimer?.invalidate()
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let hasAX = Permissions.isAccessibilityTrusted(prompt: false)
                if hasAX && !self.controller.hotkeyActive {
                    _ = self.controller.startHotkeyMonitor()
                }
                self.refreshPermissionsUI(showOnboardingIfMissing: false)
                if hasAX && self.controller.hotkeyActive && Permissions.microphoneStatus() == .authorized {
                    self.permissionTimer?.invalidate()
                    self.permissionTimer = nil
                }
            }
        }
    }
}
