import SceneKit
import AppKit
import WallpaperCore

enum LetterStyle { case matte, glass, glow }

struct ThemeSpec {
    var top: NSColor
    var bottom: NSColor
    var fog: NSColor
    var floor: NSColor
    var floorReflect: CGFloat
    var ambient: CGFloat
    var sun: CGFloat
    var defaultLetter: RGB
    var letterStyle: LetterStyle
    var clockInk: NSColor
    var envTint: NSColor
    var dust: NSColor
}

extension Theme {
    var spec: ThemeSpec {
        func c(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> NSColor { NSColor(calibratedRed: r, green: g, blue: b, alpha: 1) }
        switch self {
        case .studio:
            return ThemeSpec(top: c(0.82, 0.82, 0.82), bottom: c(0.55, 0.55, 0.55), fog: c(0.70, 0.70, 0.70),
                             floor: c(0.80, 0.80, 0.80), floorReflect: 0.08, ambient: 330, sun: 900,
                             defaultLetter: RGB(r: 0.12, g: 0.12, b: 0.12), letterStyle: .matte,
                             clockInk: .white, envTint: c(1, 1, 1), dust: .white)
        case .glass:
            return ThemeSpec(top: c(0.80, 0.90, 1.0), bottom: c(0.42, 0.60, 0.85), fog: c(0.62, 0.76, 0.92),
                             floor: c(0.78, 0.88, 0.97), floorReflect: 0.35, ambient: 380, sun: 800,
                             defaultLetter: RGB(r: 1, g: 1, b: 1), letterStyle: .glass,
                             clockInk: .white, envTint: c(0.8, 0.9, 1), dust: c(0.9, 0.97, 1))
        case .midnight:
            return ThemeSpec(top: c(0.10, 0.12, 0.26), bottom: c(0.02, 0.03, 0.08), fog: c(0.05, 0.06, 0.14),
                             floor: c(0.07, 0.08, 0.17), floorReflect: 0.30, ambient: 200, sun: 600,
                             defaultLetter: RGB(r: 0.45, g: 0.85, b: 1.0), letterStyle: .glow,
                             clockInk: c(0.5, 0.9, 1), envTint: c(0.5, 0.6, 1), dust: c(0.6, 0.85, 1))
        case .sunset:
            return ThemeSpec(top: c(1.0, 0.76, 0.55), bottom: c(0.55, 0.30, 0.45), fog: c(0.85, 0.55, 0.50),
                             floor: c(0.90, 0.70, 0.60), floorReflect: 0.12, ambient: 350, sun: 950,
                             defaultLetter: RGB(r: 1, g: 0.97, b: 0.92), letterStyle: .matte,
                             clockInk: .white, envTint: c(1, 0.85, 0.7), dust: c(1, 0.95, 0.85))
        }
    }
}

func backgroundGradient(top: NSColor, bottom: NSColor) -> NSImage {
    let size = NSSize(width: 4, height: 256)
    let image = NSImage(size: size)
    image.lockFocus()
    NSGradient(colors: [top, bottom])?.draw(in: NSRect(origin: .zero, size: size), angle: 90)
    image.unlockFocus()
    return image
}

/// Studio-like environment map: gives glossy paint and glass something to reflect.
func environmentImage(tint: NSColor) -> NSImage {
    let size = NSSize(width: 512, height: 256)
    let image = NSImage(size: size)
    image.lockFocus()
    let sky = tint.blended(withFraction: 0.5, of: .white) ?? tint
    NSGradient(colors: [sky, .white, tint.blended(withFraction: 0.6, of: .black) ?? tint])?
        .draw(in: NSRect(origin: .zero, size: size), angle: 90)
    NSColor.white.setFill()
    for r in [NSRect(x: 60, y: 150, width: 120, height: 60),
              NSRect(x: 300, y: 170, width: 160, height: 50),
              NSRect(x: 200, y: 60, width: 60, height: 30)] {
        NSBezierPath(roundedRect: r, xRadius: 10, yRadius: 10).fill()
    }
    image.unlockFocus()
    return image
}

func makeLetterMaterial(_ a: Appearance, _ spec: ThemeSpec) -> SCNMaterial {
    let base = a.letterColor ?? spec.defaultLetter
    let adj = adjustedColor(base, brightness: a.brightness)
    let color = adj.color.nsColor
    let m = SCNMaterial()
    m.lightingModel = .physicallyBased
    switch spec.letterStyle {
    case .matte:
        m.diffuse.contents = color
        m.roughness.contents = 0.35
        m.metalness.contents = 0.0
    case .glass:
        m.diffuse.contents = color
        m.roughness.contents = 0.04
        m.metalness.contents = 0.15
        m.transparency = 0.55
        m.transparencyMode = .dualLayer
        m.isDoubleSided = true
        m.fresnelExponent = 1.5
    case .glow:
        m.diffuse.contents = color
        m.roughness.contents = 0.3
        m.metalness.contents = 0.0
        m.emission.contents = color
        m.emission.intensity = 0.8
    }
    if adj.emission > 0 {
        m.emission.contents = color
        m.emission.intensity = max(m.emission.intensity, CGFloat(adj.emission))
    }
    return m
}
