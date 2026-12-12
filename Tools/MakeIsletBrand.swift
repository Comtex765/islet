// SPDX-License-Identifier: GPL-3.0-or-later
//
// Draws Islet's own brand masters, which this fork builds with instead of
// Vorssaint's (see TRADEMARKS.md):
//   Resources/Brand/Islet/AppIcon-Default.png  the app icon, 1024 px
//   Resources/Brand/Islet/logo.png             the mark for the menu bar glyph
// Run from the checkout: swift Tools/MakeIsletBrand.swift
import AppKit

let side = 1024
let out = URL(fileURLWithPath: "Resources/Brand/Islet")

func canvas(_ draw: (CGContext) -> Void) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let context = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    let cg = context.cgContext
    // Top-left origin, as the sketches below are measured.
    cg.translateBy(x: 0, y: CGFloat(side))
    cg.scaleBy(x: 1, y: -1)
    draw(cg)
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

/// A wave across the icon: the sea round the islet.
func wave(_ cg: CGContext, y: CGFloat, from x0: CGFloat, to x1: CGFloat, amplitude: CGFloat, periods: CGFloat) -> CGPath {
    let path = CGMutablePath()
    let steps = 120
    for step in 0...steps {
        let t = CGFloat(step) / CGFloat(steps)
        let point = CGPoint(x: x0 + (x1 - x0) * t, y: y + sin(t * periods * 2 * .pi) * amplitude)
        step == 0 ? path.move(to: point) : path.addLine(to: point)
    }
    return path
}

// The app icon: night-to-sea glass, the island at the top, two waves below.
let icon = canvas { cg in
    let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    let shape = CGPath(roundedRect: body, cornerWidth: 186, cornerHeight: 186, transform: nil)
    cg.saveGState()
    cg.addPath(shape)
    cg.clip()
    let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                              colors: [color(0x0B1433), color(0x123A73), color(0x1A8FB0)] as CFArray,
                              locations: [0, 0.55, 1])!
    cg.drawLinearGradient(gradient, start: CGPoint(x: 512, y: 100), end: CGPoint(x: 512, y: 924), options: [])
    // A soft light under the island, as the screen glows round it.
    let glow = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                          colors: [color(0x7FE3FF, 0.35), color(0x7FE3FF, 0)] as CFArray, locations: [0, 1])!
    cg.drawRadialGradient(glow, startCenter: CGPoint(x: 512, y: 330), startRadius: 0,
                          endCenter: CGPoint(x: 512, y: 330), endRadius: 360, options: [])
    // The island.
    let island = CGRect(x: 512 - 230, y: 330 - 66, width: 460, height: 132)
    cg.addPath(CGPath(roundedRect: island, cornerWidth: 66, cornerHeight: 66, transform: nil))
    cg.setFillColor(color(0x020204))
    cg.fillPath()
    // Its lens, and a live dot.
    cg.setFillColor(color(0x1C2740))
    cg.fillEllipse(in: CGRect(x: island.maxX - 66 - 26, y: 330 - 26, width: 52, height: 52))
    cg.setFillColor(color(0x3A4C78))
    cg.fillEllipse(in: CGRect(x: island.maxX - 66 - 10, y: 330 - 14, width: 14, height: 14))
    cg.setFillColor(color(0x5CF2C2))
    cg.fillEllipse(in: CGRect(x: island.minX + 50, y: 330 - 18, width: 36, height: 36))
    // The sea.
    cg.setLineCap(.round)
    cg.setLineWidth(40)
    cg.setStrokeColor(color(0xFFFFFF, 0.92))
    cg.addPath(wave(cg, y: 640, from: 230, to: 794, amplitude: 30, periods: 1.5))
    cg.strokePath()
    cg.setStrokeColor(color(0xFFFFFF, 0.5))
    cg.addPath(wave(cg, y: 748, from: 300, to: 724, amplitude: 24, periods: 1.5))
    cg.strokePath()
    cg.restoreGState()
    // A fine rim, as glass catches the light.
    cg.addPath(shape)
    cg.setStrokeColor(color(0xFFFFFF, 0.14))
    cg.setLineWidth(4)
    cg.strokePath()
}

// The mark: the island over one wave, solid on clear for a template glyph.
let logo = canvas { cg in
    cg.setFillColor(color(0x000000))
    cg.addPath(CGPath(roundedRect: CGRect(x: 192, y: 300, width: 640, height: 200),
                      cornerWidth: 100, cornerHeight: 100, transform: nil))
    cg.fillPath()
    cg.setLineCap(.round)
    cg.setLineWidth(84)
    cg.setStrokeColor(color(0x000000))
    cg.addPath(wave(cg, y: 650, from: 232, to: 792, amplitude: 46, periods: 1.5))
    cg.strokePath()
}

try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
try icon.write(to: out.appendingPathComponent("AppIcon-Default.png"))
try logo.write(to: out.appendingPathComponent("logo.png"))
print("Islet brand written to \(out.path)")
