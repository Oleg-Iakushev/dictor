#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
ICONSET_DIR="$(mktemp -d)/Dictor.iconset"
OUT_ICNS="$ROOT_DIR/Resources/Dictor.icns"

mkdir -p "$ICONSET_DIR" "$(dirname "$OUT_ICNS")"

swift - "$ICONSET_DIR" <<'SWIFT'
import AppKit
import CoreGraphics

let iconsetPath = CommandLine.arguments[1]
let sizes: [(Int, String)] = [
    (16, "icon_16x16.png"),
    (32, "icon_16x16@2x.png"),
    (32, "icon_32x32.png"),
    (64, "icon_32x32@2x.png"),
    (128, "icon_128x128.png"),
    (256, "icon_128x128@2x.png"),
    (256, "icon_256x256.png"),
    (512, "icon_256x256@2x.png")
]

func renderIcon(size: Int) -> Data {
    let s = CGFloat(size)
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    rep.size = NSSize(width: s, height: s)

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let ctx = NSGraphicsContext.current!.cgContext

    // macOS squircle-like rounded background
    let inset = s * 0.08
    let rect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let radius = rect.width * 0.225
    let bgPath = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    ctx.saveGState()
    ctx.addPath(bgPath)
    ctx.clip()

    let colors = [
        NSColor(calibratedRed: 0.14, green: 0.15, blue: 0.18, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.06, green: 0.07, blue: 0.09, alpha: 1.0).cgColor
    ] as CFArray
    let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.0, 1.0])!
    ctx.drawLinearGradient(grad, start: CGPoint(x: s / 2, y: s), end: CGPoint(x: s / 2, y: 0), options: [])
    ctx.restoreGState()

    // Subtle border
    ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.14).cgColor)
    ctx.setLineWidth(max(1.0, s * 0.012))
    ctx.addPath(bgPath)
    ctx.strokePath()

    // Minimalist 5-bar voice waveform with red accent center bar
    let heights: [CGFloat] = [0.22, 0.42, 0.56, 0.38, 0.20]
    let barW = rect.width * 0.082
    let gap = rect.width * 0.068
    let totalW = CGFloat(heights.count) * barW + CGFloat(heights.count - 1) * gap
    let startX = (s - totalW) / 2.0

    for (i, hFrac) in heights.enumerated() {
        let bh = rect.height * hFrac
        let bx = startX + CGFloat(i) * (barW + gap)
        let by = (s - bh) / 2.0
        let barRect = CGRect(x: bx, y: by, width: barW, height: bh)
        let barPath = CGPath(roundedRect: barRect, cornerWidth: barW / 2, cornerHeight: barW / 2, transform: nil)
        if i == 2 {
            ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.27, blue: 0.23, alpha: 1.0).cgColor)
        } else {
            ctx.setFillColor(NSColor.white.withAlphaComponent(0.94).cgColor)
        }
        ctx.addPath(barPath)
        ctx.fillPath()
    }

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

for (size, filename) in sizes {
    let data = renderIcon(size: size)
    let url = URL(fileURLWithPath: iconsetPath).appendingPathComponent(filename)
    try data.write(to: url)
}
SWIFT

iconutil -c icns "$ICONSET_DIR" -o "$OUT_ICNS"
rm -rf "$(dirname "$ICONSET_DIR")"
ls -lh "$OUT_ICNS"
