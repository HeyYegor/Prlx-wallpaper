import SceneKit
import AppKit
import WallpaperCore

private enum Fmt {
    static let time: DateFormatter = { let f = DateFormatter(); f.dateFormat = "HH:mm"; return f }()
    static let date: DateFormatter = { let f = DateFormatter(); f.dateFormat = "EEEE d MMMM"; return f }()
}

/// A clock model in the scene. `update` is called every frame; implementations only rebuild when the shown text changes.
class ClockView: SCNNode {
    func update(_ date: Date) {}
}

enum ClockFactory {
    static func make(_ style: ClockStyle, spec: ThemeSpec) -> ClockView {
        switch style {
        case .digital: return DigitalClock(ink: spec.clockInk, neon: false)
        case .neon: return DigitalClock(ink: NSColor(calibratedRed: 0.2, green: 0.95, blue: 1, alpha: 1), neon: true)
        case .analog: return AnalogClock()
        case .glassPill: return GlassPanelClock()
        case .minimal: return MinimalClock(ink: spec.clockInk)
        case .flip: return FlipClock(ink: spec.clockInk)
        }
    }
}

// MARK: Digital 3D (and neon)

final class DigitalClock: ClockView {
    private var shown = ""
    private var textNode: SCNNode?
    private let material: SCNMaterial
    private let font = appleFont(.rounded, size: 7, weight: .heavy)

    init(ink: NSColor, neon: Bool) {
        let m = SCNMaterial()
        if neon {
            m.lightingModel = .constant
            m.diffuse.contents = ink
            m.emission.contents = ink
        } else {
            m.lightingModel = .physicallyBased
            m.diffuse.contents = ink
            m.roughness.contents = 0.35
        }
        material = m
        super.init()
    }
    required init?(coder: NSCoder) { fatalError("not supported") }

    override func update(_ date: Date) {
        let s = Fmt.time.string(from: date)
        guard s != shown else { return }
        shown = s
        textNode?.removeFromParentNode()
        let n = makeTextNode(s, font: font, depth: 1.2, material: material, width: 18)
        addChildNode(n)
        textNode = n
    }
}

// MARK: Analog

final class AnalogClock: ClockView {
    private let hour = SCNNode(), minute = SCNNode(), second = SCNNode()

    override init() {
        super.init()
        let faceGeo = SCNCylinder(radius: 6, height: 0.6)
        faceGeo.materials = [Mat.matte(NSColor(calibratedWhite: 0.97, alpha: 1), roughness: 0.3)]
        let face = SCNNode(geometry: faceGeo)
        face.eulerAngles.x = .pi / 2
        addChildNode(face)

        let bezelGeo = SCNTorus(ringRadius: 6.1, pipeRadius: 0.35)
        bezelGeo.materials = [Mat.chrome()]
        let bezel = SCNNode(geometry: bezelGeo)
        bezel.eulerAngles.x = .pi / 2
        addChildNode(bezel)

        let dark = Mat.matte(NSColor(calibratedWhite: 0.1, alpha: 1), roughness: 0.4)
        for i in 0..<12 {
            let big = i % 3 == 0
            let g = SCNBox(width: big ? 0.35 : 0.2, height: big ? 1.1 : 0.6, length: 0.2, chamferRadius: 0.05)
            g.materials = [dark]
            let tick = SCNNode(geometry: g)
            let a = CGFloat(i) * .pi / 6
            tick.position = SCNVector3(sin(a) * 5.0, cos(a) * 5.0, 0.35)
            tick.eulerAngles.z = -a
            addChildNode(tick)
        }

        func hand(_ node: SCNNode, length: CGFloat, width: CGFloat, mat: SCNMaterial, z: CGFloat) {
            let g = SCNBox(width: width, height: length, length: 0.15, chamferRadius: width / 3)
            g.materials = [mat]
            let n = SCNNode(geometry: g)
            n.position = SCNVector3(0, length / 2 - length * 0.12, 0)
            node.addChildNode(n)
            node.position = SCNVector3(0, 0, z)
            addChildNode(node)
        }
        hand(hour, length: 3.2, width: 0.5, mat: dark, z: 0.5)
        hand(minute, length: 4.8, width: 0.34, mat: dark, z: 0.65)
        hand(second, length: 5.3, width: 0.12,
             mat: Mat.matte(NSColor(calibratedRed: 0.95, green: 0.15, blue: 0.1, alpha: 1), roughness: 0.3), z: 0.8)
        let capGeo = SCNCylinder(radius: 0.35, height: 0.3)
        capGeo.materials = [Mat.chrome()]
        let cap = SCNNode(geometry: capGeo)
        cap.eulerAngles.x = .pi / 2
        cap.position = SCNVector3(0, 0, 0.9)
        addChildNode(cap)
    }
    required init?(coder: NSCoder) { fatalError("not supported") }

    override func update(_ date: Date) {
        let c = Calendar.current.dateComponents([.hour, .minute, .second, .nanosecond], from: date)
        let sec = Double(c.second ?? 0) + Double(c.nanosecond ?? 0) / 1e9
        let min = Double(c.minute ?? 0) + sec / 60
        let hr = Double((c.hour ?? 0) % 12) + min / 60
        second.eulerAngles.z = CGFloat(-sec / 60 * 2 * .pi)
        minute.eulerAngles.z = CGFloat(-min / 60 * 2 * .pi)
        hour.eulerAngles.z = CGFloat(-hr / 12 * 2 * .pi)
    }
}

// MARK: Glass panel

private func glassPanelMaterial(alpha: CGFloat) -> SCNMaterial {
    let m = SCNMaterial()
    m.lightingModel = .physicallyBased
    m.diffuse.contents = NSColor.white
    m.roughness.contents = 0.06
    m.metalness.contents = 0.0
    m.transparency = alpha
    m.transparencyMode = .dualLayer
    m.isDoubleSided = true
    return m
}

final class GlassPanelClock: ClockView {
    private var shown = ""
    private var timeNode: SCNNode?
    private var dateNode: SCNNode?
    private let ink = Mat.matte(NSColor(calibratedWhite: 1, alpha: 1), roughness: 0.3)

    override init() {
        super.init()
        let rimGeo = SCNPlane(width: 22.6, height: 9.6)
        rimGeo.cornerRadius = 4.1
        let rimMat = glassPanelMaterial(alpha: 0.18)
        rimMat.emission.contents = NSColor(white: 1, alpha: 1)
        rimMat.emission.intensity = 0.15
        rimGeo.materials = [rimMat]
        let rim = SCNNode(geometry: rimGeo)
        rim.position = SCNVector3(0, 0, -0.08)
        addChildNode(rim)

        let panelGeo = SCNPlane(width: 22, height: 9)
        panelGeo.cornerRadius = 3.8
        panelGeo.materials = [glassPanelMaterial(alpha: 0.32)]
        addChildNode(SCNNode(geometry: panelGeo))
    }
    required init?(coder: NSCoder) { fatalError("not supported") }

    override func update(_ date: Date) {
        let key = Fmt.time.string(from: date) + Fmt.date.string(from: date)
        guard key != shown else { return }
        shown = key
        timeNode?.removeFromParentNode()
        dateNode?.removeFromParentNode()
        let t = makeTextNode(Fmt.time.string(from: date), font: appleFont(.sfPro, size: 5, weight: .semibold),
                             depth: 0.4, material: ink, width: 14)
        t.position = SCNVector3(0, 0.9, 0.4)
        let d = makeTextNode(Fmt.date.string(from: date), font: appleFont(.sfPro, size: 2, weight: .medium),
                             depth: 0.2, material: ink, width: 12)
        d.position = SCNVector3(0, -2.9, 0.3)
        addChildNode(t); addChildNode(d)
        timeNode = t; dateNode = d
    }
}

// MARK: Minimal + date

final class MinimalClock: ClockView {
    private var shown = ""
    private var timeNode: SCNNode?
    private var dateNode: SCNNode?
    private let ink: SCNMaterial

    init(ink: NSColor) {
        self.ink = Mat.matte(ink, roughness: 0.4)
        super.init()
    }
    required init?(coder: NSCoder) { fatalError("not supported") }

    override func update(_ date: Date) {
        let key = Fmt.time.string(from: date) + Fmt.date.string(from: date)
        guard key != shown else { return }
        shown = key
        timeNode?.removeFromParentNode()
        dateNode?.removeFromParentNode()
        let t = makeTextNode(Fmt.time.string(from: date), font: appleFont(.sfPro, size: 8, weight: .ultraLight),
                             depth: 0.5, material: ink, width: 17)
        t.position = SCNVector3(0, 1.2, 0)
        let d = makeTextNode(Fmt.date.string(from: date), font: appleFont(.sfPro, size: 2, weight: .regular),
                             depth: 0.2, material: ink, width: 11)
        d.position = SCNVector3(0, -3.6, 0)
        addChildNode(t); addChildNode(d)
        timeNode = t; dateNode = d
    }
}

// MARK: Flip cards

final class FlipClock: ClockView {
    private var shown = ""
    private var hourNode: SCNNode?
    private var minNode: SCNNode?
    private let ink: SCNMaterial
    private let fontBold = appleFont(.sfPro, size: 8, weight: .bold)

    init(ink: NSColor) {
        self.ink = Mat.matte(ink, roughness: 0.35)
        super.init()
        let cardMat = Mat.matte(NSColor(calibratedWhite: 0.10, alpha: 1), roughness: 0.35)
        for x: CGFloat in [-4.9, 4.9] {
            let g = SCNPlane(width: 8.2, height: 10.4)
            g.cornerRadius = 1.2
            g.materials = [cardMat]
            let card = SCNNode(geometry: g)
            card.position = SCNVector3(x, 0, 0)
            addChildNode(card)
            let hinge = SCNPlane(width: 8.2, height: 0.14)
            hinge.materials = [Mat.matte(.black)]
            let h = SCNNode(geometry: hinge)
            h.position = SCNVector3(x, 0, 0.03)
            addChildNode(h)
        }
        for y: CGFloat in [1.4, -1.4] {
            let g = SCNSphere(radius: 0.4)
            g.materials = [self.ink]
            let dot = SCNNode(geometry: g)
            dot.position = SCNVector3(0, y, 0.2)
            addChildNode(dot)
        }
    }
    required init?(coder: NSCoder) { fatalError("not supported") }

    override func update(_ date: Date) {
        let s = Fmt.time.string(from: date) // HH:mm
        guard s != shown, s.count == 5 else { return }
        shown = s
        hourNode?.removeFromParentNode()
        minNode?.removeFromParentNode()
        let hh = String(s.prefix(2)), mm = String(s.suffix(2))
        let h = makeTextNode(hh, font: fontBold, depth: 0.3, material: ink, width: 5.8)
        h.position = SCNVector3(-4.9, 0, 0.25)
        let m = makeTextNode(mm, font: fontBold, depth: 0.3, material: ink, width: 5.8)
        m.position = SCNVector3(4.9, 0, 0.25)
        addChildNode(h); addChildNode(m)
        hourNode = h; minNode = m
    }
}
