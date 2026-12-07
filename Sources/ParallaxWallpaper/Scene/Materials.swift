import SceneKit
import AppKit
import WallpaperCore

enum Mat {
    static func paint(_ c: NSColor) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = c
        m.metalness.contents = 0.35
        m.roughness.contents = 0.16
        return m
    }
    static func matte(_ c: NSColor, roughness: CGFloat = 0.6) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = c
        m.metalness.contents = 0.0
        m.roughness.contents = roughness
        return m
    }
    static func glass() -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = NSColor(calibratedRed: 0.10, green: 0.16, blue: 0.22, alpha: 1)
        m.metalness.contents = 0.9
        m.roughness.contents = 0.04
        return m
    }
    static func chrome() -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = NSColor(calibratedWhite: 0.92, alpha: 1)
        m.metalness.contents = 1.0
        m.roughness.contents = 0.1
        return m
    }
    static func rubber() -> SCNMaterial { matte(NSColor(calibratedWhite: 0.05, alpha: 1), roughness: 0.85) }
    static func glow(_ c: NSColor) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.diffuse.contents = c
        m.emission.contents = c
        return m
    }
}

func pt(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: x, y: y) }

extension NSBezierPath {
    func curve(_ to: NSPoint, _ c1: NSPoint, _ c2: NSPoint) {
        curve(to: to, controlPoint1: c1, controlPoint2: c2)
    }
}

/// Apple system font in one of the system designs.
func appleFont(_ design: FontDesign, size: CGFloat, weight: NSFont.Weight) -> NSFont {
    let base = NSFont.systemFont(ofSize: size, weight: weight)
    let d: NSFontDescriptor.SystemDesign
    switch design {
    case .sfPro: return base
    case .rounded: d = .rounded
    case .serif: d = .serif
    case .mono: return NSFont.monospacedSystemFont(ofSize: size, weight: weight)
    }
    if let desc = base.fontDescriptor.withDesign(d), let f = NSFont(descriptor: desc, size: size) { return f }
    return base
}

/// Extruded 3D text centered on its own origin; optionally scaled to a target width.
func makeTextNode(_ s: String, font: NSFont, depth: CGFloat, material: SCNMaterial, width: CGFloat? = nil) -> SCNNode {
    let t = SCNText(string: s, extrusionDepth: depth)
    t.font = font
    t.flatness = 0.05
    t.chamferRadius = min(0.08, depth / 4)
    t.materials = [material]
    let node = SCNNode(geometry: t)
    let (lo, hi) = node.boundingBox
    node.pivot = SCNMatrix4MakeTranslation((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, 0)
    let w = hi.x - lo.x
    if let width = width, w > 0 {
        let k = width / w
        node.scale = SCNVector3(k, k, k)
    }
    return node
}

extension RGB {
    init(_ c: NSColor) {
        let s = c.usingColorSpace(.sRGB) ?? c
        self.init(r: Double(s.redComponent), g: Double(s.greenComponent), b: Double(s.blueComponent))
    }
    var nsColor: NSColor { NSColor(calibratedRed: CGFloat(r), green: CGFloat(g), blue: CGFloat(b), alpha: 1) }
}

extension SCNAction {
    /// Animates a node's scale to (x, y, z) from wherever it is when the action starts.
    /// (SceneKit only offers uniform `scale(to:)`, so this interpolates by hand.)
    static func scaleXYZ(_ x: CGFloat, _ y: CGFloat, _ z: CGFloat, duration: TimeInterval) -> SCNAction {
        var start: SCNVector3?
        return SCNAction.customAction(duration: duration) { node, elapsed in
            let from = start ?? node.scale
            start = from
            let k = duration > 0 ? min(1, CGFloat(elapsed) / CGFloat(duration)) : 1
            node.scale = SCNVector3(from.x + (x - from.x) * k,
                                    from.y + (y - from.y) * k,
                                    from.z + (z - from.z) * k)
            if k >= 1 { start = nil }
        }
    }
}
