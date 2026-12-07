import SceneKit
import AppKit

/// Units are centimeters of the virtual "window": the screen plane is z = 0, the world is behind it (-z).
final class WallpaperScene {
    let scene = SCNScene()
    let cameraNode = SCNNode()
    let lamp = LampNode()
    private let clockAnchor = SCNNode()
    private var clockNode: SCNNode?
    private var clockString = ""

    init() {
        let haze = NSColor(calibratedWhite: 0.70, alpha: 1)
        scene.background.contents = WallpaperScene.backgroundGradient()
        scene.fogColor = haze
        scene.fogStartDistance = 60
        scene.fogEndDistance = 240

        cameraNode.camera = SCNCamera()
        cameraNode.camera?.zNear = 0.1
        cameraNode.camera?.zFar = 400
        cameraNode.position = SCNVector3(0, 0, 60)
        scene.rootNode.addChildNode(cameraNode)

        // Floor
        let floor = SCNFloor()
        floor.reflectivity = 0.08
        let fm = SCNMaterial()
        fm.diffuse.contents = NSColor(calibratedWhite: 0.80, alpha: 1)
        fm.lightingModel = .physicallyBased
        fm.roughness.contents = 0.45
        floor.materials = [fm]
        let floorNode = SCNNode(geometry: floor)
        floorNode.position = SCNVector3(0, -9.5, 0)
        scene.rootNode.addChildNode(floorNode)

        // Lights: softer ambient, stronger key light for shape and shadows
        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.intensity = 330
        ambient.light?.color = NSColor(calibratedWhite: 0.9, alpha: 1)
        scene.rootNode.addChildNode(ambient)

        let sun = SCNNode()
        sun.light = SCNLight()
        sun.light?.type = .directional
        sun.light?.intensity = 900
        sun.light?.castsShadow = true
        sun.light?.shadowMode = .deferred
        sun.light?.shadowColor = NSColor(white: 0, alpha: 0.45)
        sun.light?.shadowRadius = 6
        sun.eulerAngles = SCNVector3(-0.95, 0.55, 0)
        scene.rootNode.addChildNode(sun)

        // Big headline letters
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont(name: "Times New Roman", size: 4) ?? NSFont.systemFont(ofSize: 4),
            .kern: 2.4
        ]
        let text = SCNText(string: NSAttributedString(string: Config.headline, attributes: attrs),
                           extrusionDepth: 1.4)
        text.flatness = 0.1
        let tm = SCNMaterial()
        tm.lightingModel = .physicallyBased
        tm.diffuse.contents = NSColor(calibratedWhite: 0.12, alpha: 1)
        tm.roughness.contents = 0.4
        text.materials = [tm]
        let letters = SCNNode(geometry: text)
        let (lo, hi) = letters.boundingBox
        letters.pivot = SCNMatrix4MakeTranslation((lo.x + hi.x) / 2, lo.y, 0)
        let width = hi.x - lo.x
        if width > 0 { letters.scale = SCNVector3(36 / width, 36 / width, 36 / width) }
        letters.position = SCNVector3(0, -9.5, -38)
        scene.rootNode.addChildNode(letters)

        // Car: big, front-left, close to the screen plane
        let car = CarNode()
        car.scale = SCNVector3(1.4, 1.4, 1.4)
        car.position = SCNVector3(-8, -9.5, -4)
        car.eulerAngles.y = 0.5
        scene.rootNode.addChildNode(car)

        // Lamp: small, tucked between car and letters
        lamp.scale = SCNVector3(0.5, 0.5, 0.5)
        lamp.position = SCNVector3(10, -9.5, -16)
        lamp.eulerAngles.y = -0.6
        scene.rootNode.addChildNode(lamp)

        // Clock: far back, top right, white on the darker upper backdrop
        clockAnchor.position = SCNVector3(8, 5.5, -70)
        clockAnchor.scale = SCNVector3(1.5, 1.5, 1.5)
        scene.rootNode.addChildNode(clockAnchor)
        updateClock(Date())

        addDust()
    }

    /// Floating specks at many depths: a strong depth cue for parallax.
    private func addDust() {
        var seed: UInt64 = 42
        func rnd() -> CGFloat {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return CGFloat((seed >> 33) % 10_000) / 10_000
        }
        let m = SCNMaterial()
        m.diffuse.contents = NSColor.white
        m.emission.contents = NSColor(white: 1, alpha: 1)
        m.transparency = 0.7
        for _ in 0..<40 {
            let g = SCNSphere(radius: 0.12 + rnd() * 0.15)
            g.materials = [m]
            let n = SCNNode(geometry: g)
            n.position = SCNVector3(-30 + rnd() * 60, -6 + rnd() * 22, -3 - rnd() * 85)
            let drift = SCNAction.moveBy(x: 0, y: 1.5 + rnd() * 2, z: 0, duration: 6 + Double(rnd()) * 6)
            drift.timingMode = .easeInEaseOut
            n.runAction(.repeatForever(.sequence([drift, drift.reversed()])))
            scene.rootNode.addChildNode(n)
        }
    }

    private static func backgroundGradient() -> NSImage {
        let size = NSSize(width: 4, height: 256)
        let image = NSImage(size: size)
        image.lockFocus()
        NSGradient(colors: [NSColor(calibratedWhite: 0.82, alpha: 1),
                            NSColor(calibratedWhite: 0.55, alpha: 1)])?
            .draw(in: NSRect(origin: .zero, size: size), angle: 90)
        image.unlockFocus()
        return image
    }

    func updateClock(_ date: Date) {
        let s = ClockText.string(for: date)
        guard s != clockString else { return }
        clockString = s
        clockNode?.removeFromParentNode()
        let node = ClockText.makeNode(for: date)
        clockAnchor.addChildNode(node)
        clockNode = node
    }

    /// `gazeX`/`gazeY` in -1...1.
    func lookAt(gazeX: Double, gazeY: Double) {
        lamp.look(towardX: gazeX, y: gazeY)
    }
}
