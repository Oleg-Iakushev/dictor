import AppKit
import DictorCore
import QuartzCore

@MainActor
final class RecordingHUD {
    private let panel: NSPanel
    private let dotView: NSView
    private let barViews: [NSView]
    private var levelHistory: [CGFloat]
    private var smoothedLevel: CGFloat = 0
    private let spinner: NSProgressIndicator
    private let statusLabel: NSTextField
    private var isVisibleTarget = false

    init() {
        let width: CGFloat = 184
        let height: CGFloat = 42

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
        panel.alphaValue = 0
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]

        let container = NSVisualEffectView(frame: NSRect(x: 0, y: 0, width: width, height: height))
        container.appearance = NSAppearance(named: .darkAqua)
        container.material = .hudWindow
        container.state = .active
        container.wantsLayer = true
        container.layer?.cornerRadius = height / 2
        container.layer?.masksToBounds = true
        container.layer?.borderWidth = 0.5
        container.layer?.borderColor = NSColor.white.withAlphaComponent(0.16).cgColor
        panel.contentView = container

        dotView = NSView(frame: NSRect(x: 17, y: 16, width: 10, height: 10))
        dotView.wantsLayer = true
        dotView.layer?.backgroundColor = NSColor(calibratedRed: 1.0, green: 0.27, blue: 0.23, alpha: 1.0).cgColor
        dotView.layer?.cornerRadius = 5
        container.addSubview(dotView)

        var bars: [NSView] = []
        let barCount = 10
        let startX: CGFloat = 40
        for i in 0..<barCount {
            let bar = NSView(frame: NSRect(x: startX + CGFloat(i) * 7.2, y: 19, width: 3.5, height: 4))
            bar.wantsLayer = true
            bar.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.92).cgColor
            bar.layer?.cornerRadius = 1.75
            container.addSubview(bar)
            bars.append(bar)
        }
        barViews = bars
        levelHistory = Array(repeating: 0, count: barCount)

        spinner = NSProgressIndicator(frame: NSRect(x: 17, y: 13, width: 16, height: 16))
        spinner.style = .spinning
        spinner.controlSize = .small
        spinner.isHidden = true
        container.addSubview(spinner)

        statusLabel = NSTextField(labelWithString: "RU")
        statusLabel.font = .systemFont(ofSize: 12, weight: .semibold)
        statusLabel.textColor = NSColor.white.withAlphaComponent(0.9)
        statusLabel.frame = NSRect(x: 126, y: 12, width: 44, height: 18)
        statusLabel.alignment = .right
        container.addSubview(statusLabel)
    }

    func update(state: DictationState, language: DictorLanguage) {
        switch state {
        case .recording:
            dotView.isHidden = false
            startDotPulse()
            spinner.isHidden = true
            spinner.stopAnimation(nil)
            for bar in barViews { bar.isHidden = false }
            statusLabel.stringValue = language.hudBadge
            smoothedLevel = 0
            levelHistory = Array(repeating: 0, count: barViews.count)
            renderBars()
            showAnimated()

        case .finalizing:
            stopDotPulse()
            dotView.isHidden = true
            for bar in barViews { bar.isHidden = true }
            spinner.isHidden = false
            spinner.startAnimation(nil)
            statusLabel.stringValue = "···"
            showAnimated()

        case .loading, .ready, .error:
            stopDotPulse()
            spinner.stopAnimation(nil)
            hideAnimated()
        }
    }

    func updateLevel(_ rms: Float) {
        let raw = CGFloat(AudioMath.normalizedLevel(rms: rms))
        smoothedLevel = smoothedLevel * 0.35 + raw * 0.65
        if !levelHistory.isEmpty {
            levelHistory.removeFirst()
            levelHistory.append(smoothedLevel)
        }
        renderBars()
    }

    private func showAnimated() {
        isVisibleTarget = true
        positionBottomCenter()
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.12
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1.0
        }
    }

    private func hideAnimated() {
        guard isVisibleTarget || panel.isVisible else { return }
        isVisibleTarget = false
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.15
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().alphaValue = 0.0
        }, completionHandler: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, !self.isVisibleTarget else { return }
                self.panel.orderOut(nil)
            }
        })
    }

    private func startDotPulse() {
        guard dotView.layer?.animation(forKey: "dictorPulse") == nil else { return }
        let anim = CABasicAnimation(keyPath: "opacity")
        anim.fromValue = 1.0
        anim.toValue = 0.42
        anim.duration = 0.65
        anim.autoreverses = true
        anim.repeatCount = .infinity
        anim.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        dotView.layer?.add(anim, forKey: "dictorPulse")
    }

    private func stopDotPulse() {
        dotView.layer?.removeAnimation(forKey: "dictorPulse")
        dotView.layer?.opacity = 1.0
    }

    private func renderBars() {
        for (i, bar) in barViews.enumerated() {
            let level = i < levelHistory.count ? levelHistory[i] : 0
            let h = 4.0 + 22.0 * level
            let y = (42.0 - h) / 2.0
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
