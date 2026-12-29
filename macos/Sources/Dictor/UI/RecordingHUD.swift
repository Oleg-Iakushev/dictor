import AppKit
import DictorCore

@MainActor
final class RecordingHUD {
    private let panel: NSPanel
    private let dotView: NSView
    private let barViews: [NSView]
    private var levelHistory: [CGFloat]
    private let spinner: NSProgressIndicator
    private let statusLabel: NSTextField

    init() {
        let width: CGFloat = 176
        let height: CGFloat = 40

        panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: width, height: height),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .floating
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]

        let container = NSVisualEffectView(frame: NSRect(x: 0, y: 0, width: width, height: height))
        container.appearance = NSAppearance(named: .darkAqua)
        container.material = .hudWindow
        container.state = .active
        container.wantsLayer = true
        container.layer?.cornerRadius = height / 2
        container.layer?.masksToBounds = true
        panel.contentView = container

        dotView = NSView(frame: NSRect(x: 16, y: 15, width: 10, height: 10))
        dotView.wantsLayer = true
        dotView.layer?.backgroundColor = NSColor.systemRed.cgColor
        dotView.layer?.cornerRadius = 5
        container.addSubview(dotView)

        var bars: [NSView] = []
        let barCount = 10
        let startX: CGFloat = 38
        for i in 0..<barCount {
            let bar = NSView(frame: NSRect(x: startX + CGFloat(i) * 7, y: 18, width: 3.5, height: 4))
            bar.wantsLayer = true
            bar.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.9).cgColor
            bar.layer?.cornerRadius = 1.75
            container.addSubview(bar)
            bars.append(bar)
        }
        barViews = bars
        levelHistory = Array(repeating: 0, count: barCount)

        spinner = NSProgressIndicator(frame: NSRect(x: 16, y: 12, width: 16, height: 16))
        spinner.style = .spinning
        spinner.controlSize = .small
        spinner.isHidden = true
        container.addSubview(spinner)

        statusLabel = NSTextField(labelWithString: "RU")
        statusLabel.font = .systemFont(ofSize: 12, weight: .semibold)
        statusLabel.textColor = NSColor.white.withAlphaComponent(0.9)
        statusLabel.frame = NSRect(x: 120, y: 11, width: 44, height: 18)
        statusLabel.alignment = .right
        container.addSubview(statusLabel)
    }

    func update(state: DictationState, language: DictorLanguage) {
        switch state {
        case .recording:
            dotView.isHidden = false
            spinner.isHidden = true
            spinner.stopAnimation(nil)
            for bar in barViews { bar.isHidden = false }
            statusLabel.stringValue = language.hudBadge
            levelHistory = Array(repeating: 0, count: barViews.count)
            renderBars()
            positionBottomCenter()
            panel.orderFrontRegardless()

        case .finalizing:
            dotView.isHidden = true
            for bar in barViews { bar.isHidden = true }
            spinner.isHidden = false
            spinner.startAnimation(nil)
            statusLabel.stringValue = "..."
            positionBottomCenter()
            panel.orderFrontRegardless()

        case .loading, .ready, .error:
            spinner.stopAnimation(nil)
            panel.orderOut(nil)
        }
    }

    func updateLevel(_ rms: Float) {
        let level = CGFloat(AudioMath.normalizedLevel(rms: rms))
        if !levelHistory.isEmpty {
            levelHistory.removeFirst()
            levelHistory.append(level)
        }
        renderBars()
    }

    private func renderBars() {
        for (i, bar) in barViews.enumerated() {
            let level = i < levelHistory.count ? levelHistory[i] : 0
            let h = 4.0 + 22.0 * level
            let y = (40.0 - h) / 2.0
            bar.frame = NSRect(x: bar.frame.origin.x, y: y, width: 3.5, height: h)
        }
    }

    private func positionBottomCenter() {
        let mouseLoc = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouseLoc, $0.frame, false) } ?? NSScreen.main
        guard let visible = screen?.visibleFrame else { return }
        let x = visible.midX - panel.frame.width / 2
        let y = visible.minY + 48
        panel.setFrameOrigin(NSPoint(x: x, y: y))
    }
}
