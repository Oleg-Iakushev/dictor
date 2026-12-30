import AppKit
import DictorCore

@MainActor
final class OnboardingWindowController {
    static let repoURL = URL(string: "https://github.com/Oleg-Iakushev/dictor")!

    private let window: NSWindow
    private let titleLabel: NSTextField
    private let subtitleLabel: NSTextField
    private let micStatusLabel: NSTextField
    private let micButton: NSButton
    private let axStatusLabel: NSTextField
    private let axButton: NSButton
    private let footerLabel: NSTextField
    private let starButton: NSButton

    private var l10n: L10n
    private var lastHasMicrophone = false
    private var lastHasAccessibility = false

    init(l10n: L10n) {
        self.l10n = l10n

        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 430, height: 278),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = l10n.onboardingWindowTitle
        window.isReleasedWhenClosed = false
        window.center()

        let content = NSView(frame: window.contentView!.bounds)
        window.contentView = content

        titleLabel = NSTextField(labelWithString: l10n.onboardingTitle)
        titleLabel.font = .systemFont(ofSize: 16, weight: .semibold)
        titleLabel.frame = NSRect(x: 24, y: 228, width: 382, height: 24)
        content.addSubview(titleLabel)

        subtitleLabel = NSTextField(labelWithString: l10n.onboardingSubtitle)
        subtitleLabel.font = .systemFont(ofSize: 12)
        subtitleLabel.textColor = .secondaryLabelColor
        subtitleLabel.maximumNumberOfLines = 2
        subtitleLabel.lineBreakMode = .byWordWrapping
        subtitleLabel.frame = NSRect(x: 24, y: 190, width: 382, height: 34)
        content.addSubview(subtitleLabel)

        micStatusLabel = NSTextField(labelWithString: l10n.onboardingMicStep(granted: false))
        micStatusLabel.font = .systemFont(ofSize: 13, weight: .medium)
        micStatusLabel.frame = NSRect(x: 24, y: 150, width: 250, height: 22)
        content.addSubview(micStatusLabel)

        micButton = NSButton(title: l10n.onboardingActionButton(granted: false), target: nil, action: nil)
        micButton.bezelStyle = .rounded
        micButton.frame = NSRect(x: 302, y: 145, width: 104, height: 28)
        content.addSubview(micButton)

        axStatusLabel = NSTextField(labelWithString: l10n.onboardingAccessibilityStep(granted: false))
        axStatusLabel.font = .systemFont(ofSize: 13, weight: .medium)
        axStatusLabel.frame = NSRect(x: 24, y: 108, width: 250, height: 22)
        content.addSubview(axStatusLabel)

        axButton = NSButton(title: l10n.onboardingActionButton(granted: false), target: nil, action: nil)
        axButton.bezelStyle = .rounded
        axButton.frame = NSRect(x: 302, y: 103, width: 104, height: 28)
        content.addSubview(axButton)

        footerLabel = NSTextField(labelWithString: l10n.onboardingFooter)
        footerLabel.font = .systemFont(ofSize: 11)
        footerLabel.textColor = .secondaryLabelColor
        footerLabel.maximumNumberOfLines = 3
        footerLabel.lineBreakMode = .byWordWrapping
        footerLabel.frame = NSRect(x: 24, y: 44, width: 382, height: 48)
        content.addSubview(footerLabel)

        starButton = NSButton(title: l10n.onboardingStarButton, target: nil, action: nil)
        starButton.isBordered = false
        starButton.font = .systemFont(ofSize: 11, weight: .medium)
        starButton.contentTintColor = .linkColor
        starButton.frame = NSRect(x: 24, y: 12, width: 300, height: 20)
        starButton.alignment = .left
        content.addSubview(starButton)

        micButton.target = self
        micButton.action = #selector(openMic)
        axButton.target = self
        axButton.action = #selector(openAX)
        starButton.target = self
        starButton.action = #selector(openGitHub)
    }

    func apply(l10n: L10n) {
        self.l10n = l10n
        window.title = l10n.onboardingWindowTitle
        titleLabel.stringValue = l10n.onboardingTitle
        subtitleLabel.stringValue = l10n.onboardingSubtitle
        footerLabel.stringValue = l10n.onboardingFooter
        starButton.title = l10n.onboardingStarButton
        renderPermissionRows(hasMicrophone: lastHasMicrophone, hasAccessibility: lastHasAccessibility)
    }

    func update(hasMicrophone: Bool, hasAccessibility: Bool) {
        lastHasMicrophone = hasMicrophone
        lastHasAccessibility = hasAccessibility
        renderPermissionRows(hasMicrophone: hasMicrophone, hasAccessibility: hasAccessibility)

        if hasMicrophone && hasAccessibility {
            window.orderOut(nil)
        }
    }

    private func renderPermissionRows(hasMicrophone: Bool, hasAccessibility: Bool) {
        micStatusLabel.stringValue = l10n.onboardingMicStep(granted: hasMicrophone)
        micButton.isEnabled = !hasMicrophone
        micButton.title = l10n.onboardingActionButton(granted: hasMicrophone)

        axStatusLabel.stringValue = l10n.onboardingAccessibilityStep(granted: hasAccessibility)
        axButton.isEnabled = !hasAccessibility
        axButton.title = l10n.onboardingActionButton(granted: hasAccessibility)
    }

    func show() {
        NSApplication.shared.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func close() {
        window.orderOut(nil)
    }

    @objc private func openMic() {
        Permissions.openMicrophoneSettings()
    }

    @objc private func openAX() {
        Permissions.openAccessibilitySettings()
    }

    @objc private func openGitHub() {
        NSWorkspace.shared.open(Self.repoURL)
    }
}
