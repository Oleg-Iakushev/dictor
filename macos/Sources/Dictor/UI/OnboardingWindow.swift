import AppKit
import DictorCore

@MainActor
private final class StepCardView: NSView {
    private let iconBadge = NSView(frame: NSRect(x: 14, y: 14, width: 36, height: 36))
    private let iconView = NSImageView(frame: NSRect(x: 9, y: 9, width: 18, height: 18))
    private let titleLabel = NSTextField(labelWithString: "")
    private let descLabel = NSTextField(labelWithString: "")
    let actionButton = NSButton(title: "", target: nil, action: nil)

    private let pendingSymbolName: String
    private var isGranted = false
    private var isHighlighted = false

    init(frame: NSRect, pendingSymbolName: String) {
        self.pendingSymbolName = pendingSymbolName
        super.init(frame: frame)

        wantsLayer = true
        layer?.cornerRadius = 10
        layer?.borderWidth = 1

        iconBadge.wantsLayer = true
        iconBadge.layer?.cornerRadius = 8
        addSubview(iconBadge)

        iconView.imageScaling = .scaleProportionallyDown
        iconBadge.addSubview(iconView)

        titleLabel.font = .systemFont(ofSize: 13, weight: .semibold)
        titleLabel.textColor = .labelColor
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.frame = NSRect(x: 62, y: 33, width: 224, height: 18)
        addSubview(titleLabel)

        descLabel.font = .systemFont(ofSize: 11, weight: .regular)
        descLabel.textColor = .secondaryLabelColor
        descLabel.lineBreakMode = .byTruncatingTail
        descLabel.frame = NSRect(x: 62, y: 14, width: 224, height: 16)
        addSubview(descLabel)

        actionButton.bezelStyle = .rounded
        actionButton.frame = NSRect(x: 294, y: 18, width: 100, height: 28)
        addSubview(actionButton)
    }

    required init?(coder: NSCoder) { nil }

    override func updateLayer() {
        super.updateLayer()
        effectiveAppearance.performAsCurrentDrawingAppearance {
            if isHighlighted {
                layer?.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.09).cgColor
                layer?.borderColor = NSColor.controlAccentColor.withAlphaComponent(0.38).cgColor
            } else {
                layer?.backgroundColor = NSColor.labelColor.withAlphaComponent(0.04).cgColor
                layer?.borderColor = NSColor.separatorColor.withAlphaComponent(0.55).cgColor
            }

            if isGranted {
                iconBadge.layer?.backgroundColor = NSColor.systemGreen.withAlphaComponent(0.15).cgColor
            } else {
                iconBadge.layer?.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.14).cgColor
            }
        }
    }

    func configure(
        title: String,
        description: String,
        buttonTitle: String,
        granted: Bool,
        highlighted: Bool
    ) {
        self.isGranted = granted
        self.isHighlighted = highlighted

        titleLabel.stringValue = title
        descLabel.stringValue = description
        actionButton.title = buttonTitle
        actionButton.isEnabled = !granted
        actionButton.keyEquivalent = highlighted ? "\r" : ""

        let cfg = NSImage.SymbolConfiguration(pointSize: 15, weight: .medium)
        if granted {
            iconView.image = NSImage(systemSymbolName: "checkmark.circle.fill", accessibilityDescription: nil)?
                .withSymbolConfiguration(cfg)
            iconView.contentTintColor = .systemGreen
        } else {
            iconView.image = NSImage(systemSymbolName: pendingSymbolName, accessibilityDescription: nil)?
                .withSymbolConfiguration(cfg)
            iconView.contentTintColor = .controlAccentColor
        }

        alphaValue = granted ? 0.78 : 1.0
        needsDisplay = true
        updateLayer()
    }
}

@MainActor
final class OnboardingWindowController {
    static let repoURL = URL(string: "https://github.com/Oleg-Iakushev/dictor")!

    private let window: NSWindow
    private let titleLabel: NSTextField
    private let subtitleLabel: NSTextField
    private let micCard: StepCardView
    private let axCard: StepCardView
    private let footerLabel: NSTextField
    private let starButton: NSButton

    private let onTapMicrophone: () -> Void
    private let onTapAccessibility: () -> Void

    private var l10n: L10n
    private var lastState = PermissionSetupState(microphone: .notDetermined, hasAccessibility: false)

    init(
        l10n: L10n,
        onTapMicrophone: @escaping () -> Void,
        onTapAccessibility: @escaping () -> Void
    ) {
        self.l10n = l10n
        self.onTapMicrophone = onTapMicrophone
        self.onTapAccessibility = onTapAccessibility

        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 456, height: 308),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = l10n.onboardingWindowTitle
        window.isReleasedWhenClosed = false
        window.level = .floating
        window.collectionBehavior = [.moveToActiveSpace]
        window.center()

        let backdrop = NSVisualEffectView(frame: window.contentView!.bounds)
        backdrop.material = .windowBackground
        backdrop.blendingMode = .behindWindow
        backdrop.state = .active
        window.contentView = backdrop

        let iconImageView = NSImageView(frame: NSRect(x: 24, y: 232, width: 52, height: 52))
        iconImageView.image = NSApplication.shared.applicationIconImage
        iconImageView.imageScaling = .scaleProportionallyUpOrDown
        backdrop.addSubview(iconImageView)

        titleLabel = NSTextField(labelWithString: l10n.onboardingTitle)
        titleLabel.font = .systemFont(ofSize: 16, weight: .semibold)
        titleLabel.textColor = .labelColor
        titleLabel.frame = NSRect(x: 90, y: 260, width: 342, height: 22)
        backdrop.addSubview(titleLabel)

        subtitleLabel = NSTextField(labelWithString: l10n.onboardingSubtitle)
        subtitleLabel.font = .systemFont(ofSize: 12)
        subtitleLabel.textColor = .secondaryLabelColor
        subtitleLabel.maximumNumberOfLines = 2
        subtitleLabel.lineBreakMode = .byWordWrapping
        subtitleLabel.frame = NSRect(x: 90, y: 226, width: 342, height: 32)
        backdrop.addSubview(subtitleLabel)

        micCard = StepCardView(frame: NSRect(x: 24, y: 144, width: 408, height: 64), pendingSymbolName: "mic.fill")
        backdrop.addSubview(micCard)

        axCard = StepCardView(frame: NSRect(x: 24, y: 68, width: 408, height: 64), pendingSymbolName: "hand.raised.fill")
        backdrop.addSubview(axCard)

        footerLabel = NSTextField(labelWithString: l10n.onboardingFooter)
        footerLabel.font = .systemFont(ofSize: 11)
        footerLabel.textColor = .secondaryLabelColor
        footerLabel.frame = NSRect(x: 24, y: 22, width: 240, height: 18)
        backdrop.addSubview(footerLabel)

        starButton = NSButton(title: l10n.onboardingStarButton, target: nil, action: nil)
        starButton.isBordered = false
        starButton.font = .systemFont(ofSize: 11, weight: .medium)
        starButton.contentTintColor = .linkColor
        starButton.imagePosition = .imageLeading
        let starCfg = NSImage.SymbolConfiguration(pointSize: 11, weight: .medium)
        starButton.image = NSImage(systemSymbolName: "star", accessibilityDescription: nil)?
            .withSymbolConfiguration(starCfg)
        starButton.alignment = .right
        starButton.frame = NSRect(x: 274, y: 20, width: 158, height: 22)
        backdrop.addSubview(starButton)

        micCard.actionButton.target = self
        micCard.actionButton.action = #selector(handleMicTap)
        axCard.actionButton.target = self
        axCard.actionButton.action = #selector(handleAccessibilityTap)
        starButton.target = self
        starButton.action = #selector(openGitHub)

        render(state: lastState)
    }

    func apply(l10n: L10n) {
        self.l10n = l10n
        window.title = l10n.onboardingWindowTitle
        titleLabel.stringValue = l10n.onboardingTitle
        subtitleLabel.stringValue = l10n.onboardingSubtitle
        footerLabel.stringValue = l10n.onboardingFooter
        starButton.title = l10n.onboardingStarButton
        render(state: lastState)
    }

    func update(state: PermissionSetupState) {
        lastState = state
        render(state: state)

        if state.isComplete {
            window.orderOut(nil)
        }
    }

    private func render(state: PermissionSetupState) {
        let micActive: Bool
        let axActive: Bool
        switch state.activeStep {
        case .microphone:
            micActive = true
            axActive = false
        case .accessibility:
            micActive = false
            axActive = true
        case .complete:
            micActive = false
            axActive = false
        }

        micCard.configure(
            title: l10n.onboardingMicTitle,
            description: l10n.onboardingMicDescription,
            buttonTitle: l10n.onboardingMicButton(state: state.microphone),
            granted: state.hasMicrophone,
            highlighted: micActive
        )

        axCard.configure(
            title: l10n.onboardingAccessibilityTitle,
            description: l10n.onboardingAccessibilityDescription,
            buttonTitle: l10n.onboardingActionButton(granted: state.hasAccessibility),
            granted: state.hasAccessibility,
            highlighted: axActive
        )
    }

    func show() {
        NSApplication.shared.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func close() {
        window.orderOut(nil)
    }

    @objc private func handleMicTap() {
        onTapMicrophone()
    }

    @objc private func handleAccessibilityTap() {
        onTapAccessibility()
    }

    @objc private func openGitHub() {
        NSWorkspace.shared.open(Self.repoURL)
    }
}
