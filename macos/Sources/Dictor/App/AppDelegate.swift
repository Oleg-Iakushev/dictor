import AppKit
import DictorCore
import Sparkle

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = SettingsStore()
    private let controller = DictationController()
    private var l10n: L10n = L10n.resolved(preference: .auto)
    private var updaterController: SPUStandardUpdaterController?
    private var menuBar: MenuBarController?
    private var hud: RecordingHUD?
    private var onboarding: OnboardingWindowController?
    private var permissionTimer: Timer?
    private var workspaceObservers: [NSObjectProtocol] = []
    private var didPromptAccessibilityThisSession = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        if Bundle.main.bundleURL.pathExtension == "app" {
            updaterController = SPUStandardUpdaterController(
                startingUpdater: true,
                updaterDelegate: nil,
                userDriverDelegate: nil
            )
        }

        let muteEnabled = settings.muteWhileRecording
        let language = settings.dictationLanguage
        let trigger = settings.hotkeyTrigger
        let savedAppLang = settings.appLanguage
        self.l10n = L10n.resolved(preference: savedAppLang)

        controller.muteWhileRecording = muteEnabled
        controller.language = language
        controller.hotkeyTrigger = trigger

        let hud = RecordingHUD()
        self.hud = hud

        let onboarding = OnboardingWindowController(
            l10n: l10n,
            onTapMicrophone: { [weak self] in
                self?.handleOnboardingMicrophoneTap()
            },
            onTapAccessibility: { [weak self] in
                self?.handleOnboardingAccessibilityTap()
            }
        )
        self.onboarding = onboarding

        let menuBar = MenuBarController(
            l10n: l10n,
            appLanguage: savedAppLang,
            language: language,
            trigger: trigger,
            muteWhileRecording: muteEnabled,
            onMenuWillOpen: { [weak self] in
                self?.handleMenuWillOpen()
            },
            onOpenOnboarding: { [weak self] in
                self?.refreshPermissionsUI(showOnboardingIfMissing: true)
            },
            onReload: { [weak self] in self?.controller.reloadModels() },
            onSelectLanguage: { [weak self] lang in
                self?.settings.dictationLanguage = lang
                self?.controller.language = lang
                self?.refreshPermissionsUI(showOnboardingIfMissing: false)
            },
            onSelectTrigger: { [weak self] newTrigger in
                self?.settings.hotkeyTrigger = newTrigger
                self?.controller.hotkeyTrigger = newTrigger
                self?.refreshPermissionsUI(showOnboardingIfMissing: false)
            },
            onSelectAppLanguage: { [weak self] pref in
                guard let self else { return }
                self.settings.appLanguage = pref
                let updated = L10n.resolved(preference: pref)
                self.l10n = updated
                self.menuBar?.apply(l10n: updated, appLanguage: pref)
                self.onboarding?.apply(l10n: updated)
                self.refreshPermissionsUI(showOnboardingIfMissing: false)
            },
            onToggleMuteWhileRecording: { [weak self] enabled in
                self?.settings.muteWhileRecording = enabled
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
        controller.onMissingMicrophonePermission = { [weak self] in
            self?.refreshPermissionsUI(showOnboardingIfMissing: true)
            self?.startPermissionPolling()
        }

        installWorkspaceLifecycleObservers()
        resetStaleTCCIfUpdated()

        let setupState = Permissions.currentSetupState()
        controller.start(startHotkey: setupState.hasAccessibility)
        refreshPermissionsUI(showOnboardingIfMissing: !setupState.isComplete)

        if !setupState.isComplete || !controller.hotkeyActive {
            startPermissionPolling()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        permissionTimer?.invalidate()
        permissionTimer = nil
        let center = NSWorkspace.shared.notificationCenter
        for obs in workspaceObservers {
            center.removeObserver(obs)
        }
        workspaceObservers.removeAll()
        controller.stop()
    }

    private func installWorkspaceLifecycleObservers() {
        let center = NSWorkspace.shared.notificationCenter
        let names: [Notification.Name] = [
            NSWorkspace.willSleepNotification,
            NSWorkspace.screensDidSleepNotification,
            NSWorkspace.sessionDidResignActiveNotification
        ]
        for name in names {
            let obs = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.controller.cancelActiveSession()
                }
            }
            workspaceObservers.append(obs)
        }
    }

    private func handleMenuWillOpen() {
        let setupState = Permissions.currentSetupState()
        refreshPermissionsUI(showOnboardingIfMissing: false)
        if !setupState.isComplete || !controller.hotkeyActive {
            startPermissionPolling()
        }
    }

    private func resetStaleTCCIfUpdated() {
        guard Bundle.main.bundleURL.pathExtension == "app",
              let bundleID = Bundle.main.bundleIdentifier, !bundleID.isEmpty else {
            return
        }

        let currentFingerprint = Permissions.currentBuildFingerprint()
        let decision = Permissions.decideStaleTCCReset(
            previousFingerprint: settings.lastLaunchedBuildFingerprint,
            hasPriorAppLaunch: settings.hasPriorAppLaunch,
            currentFingerprint: currentFingerprint,
            hasAccessibility: Permissions.isAccessibilityTrusted(prompt: false),
            microphoneStatus: Permissions.microphoneStatus()
        )

        settings.lastLaunchedBuildFingerprint = currentFingerprint

        if decision.resetAccessibility {
            Permissions.resetTCC(service: "Accessibility", bundleIdentifier: bundleID)
        }
        if decision.resetMicrophone {
            Permissions.resetTCC(service: "Microphone", bundleIdentifier: bundleID)
        }
    }

    private func handleOnboardingMicrophoneTap() {
        switch Permissions.currentSetupState().microphone {
        case .notDetermined:
            Task { @MainActor [weak self] in
                _ = await Permissions.requestMicrophone()
                self?.refreshPermissionsUI(showOnboardingIfMissing: true)
            }
        case .denied:
            Permissions.openMicrophoneSettings()
        case .granted:
            break
        }
    }

    private func handleOnboardingAccessibilityTap() {
        if !didPromptAccessibilityThisSession {
            didPromptAccessibilityThisSession = true
            _ = Permissions.isAccessibilityTrusted(prompt: true)
        } else {
            Permissions.openAccessibilitySettings()
        }
        refreshPermissionsUI(showOnboardingIfMissing: false)
    }

    private func refreshPermissionsUI(showOnboardingIfMissing: Bool) {
        let setupState = Permissions.currentSetupState()
        menuBar?.update(
            state: controller.state,
            language: controller.language,
            trigger: controller.hotkeyTrigger,
            hasAccessibility: setupState.hasAccessibility,
            hasMicrophone: setupState.hasMicrophone
        )
        onboarding?.update(state: setupState)
        if showOnboardingIfMissing && !setupState.isComplete {
            onboarding?.show()
        }
    }

    private func startPermissionPolling() {
        if permissionTimer != nil { return }
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let setupState = Permissions.currentSetupState()
                if setupState.hasAccessibility && !self.controller.hotkeyActive {
                    _ = self.controller.startHotkeyMonitor()
                }
                self.refreshPermissionsUI(showOnboardingIfMissing: false)
                if setupState.isComplete && self.controller.hotkeyActive {
                    self.permissionTimer?.invalidate()
                    self.permissionTimer = nil
                }
            }
        }
    }
}
