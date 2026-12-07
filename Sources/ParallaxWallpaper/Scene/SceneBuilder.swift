import SceneKit
import AppKit
import WallpaperCore

/// Units are centimeters of the virtual "window": the screen plane is z = 0, the world is behind it (-z).
final class WallpaperScene {
    let scene = SCNScene()
    let cameraNode = SCNNode()
    private let clock: ClockView

    init(appearance a: Appearance) {
        let spec = a.theme.spec
        clock = ClockFactory.make(a.clock, spec: spec)

        scene.background.contents = backgroundGradient(top: spec.top, bottom: spec.bottom)
        scene.fogColor = spec.fog
        scene.fogStartDistance = 60
        scene.fogEndDistance = 240
        scene.lightingEnvironment.contents = environmentImage(tint: spec.envTint)
        scene.lightingEnvironment.intensity = 1.0

        let cam = SCNCamera()
        cam.zNear = 0.1
        cam.zFar = 400
        if a.clock == .neon || spec.letterStyle == .glow {
            cam.wantsHDR = true
            cam.bloomIntensity = 0.9
            cam.bloomThreshold = 0.75
            cam.bloomBlurRadius = 10
        }
        cameraNode.camera = cam
        cameraNode.position = SCNVector3(0, 0, 45)
        scene.rootNode.addChildNode(cameraNode)

        // Floor
        let floor = SCNFloor()
        floor.reflectivity = spec.floorReflect
        let fm = SCNMaterial()
        fm.lightingModel = .physicallyBased
        fm.diffuse.contents = spec.floor
        fm.roughness.contents = 0.4
        floor.materials = [fm]
        let floorNode = SCNNode(geometry: floor)
        floorNode.position = SCNVector3(0, -9.5, 0)
        scene.rootNode.addChildNode(floorNode)

        // Lights
        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.intensity = spec.ambient
        scene.rootNode.addChildNode(ambient)

        let sun = SCNNode()
        sun.light = SCNLight()
        sun.light?.type = .directional
        sun.light?.intensity = spec.sun
        sun.light?.castsShadow = true
        sun.light?.shadowMode = .deferred
        sun.light?.shadowColor = NSColor(white: 0, alpha: 0.45)
        sun.light?.shadowRadius = 6
        sun.eulerAngles = SCNVector3(-0.95, 0.55, 0)
        scene.rootNode.addChildNode(sun)

        addHeadline(a, spec)

        // Character: front-left, close to the screen plane
        let hero = HeroFactory.make(a.hero)
        let s: CGFloat = a.hero == .mouse ? 1.5 : (a.hero == .pickup ? 1.15 : 1.4)
        hero.scale = SCNVector3(s, s, s)
        hero.position = SCNVector3(-8, -9.5, -4)
        hero.eulerAngles.y = 0.5
        scene.rootNode.addChildNode(hero)
        hero.startIdle()

        // Lamp: hops by itself around the letters
        let lamp = LampNode()
        lamp.scale = SCNVector3(0.5, 0.5, 0.5)
        lamp.position = SCNVector3(10, -9.5, -24)
        scene.rootNode.addChildNode(lamp)
        lamp.startHopping()

        // Clock: upper right, mid-depth
        clock.position = SCNVector3(8.5, 5.5, -28)
        scene.rootNode.addChildNode(clock)
        clock.update(Date())

        addDust(spec.dust)
    }

    private func addHeadline(_ a: Appearance, _ spec: ThemeSpec) {
        let weight: NSFont.Weight = a.font == .rounded ? .heavy : (a.font == .serif ? .semibold : .bold)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: appleFont(a.font, size: 4, weight: weight),
            .kern: 2.2
        ]
        let text = SCNText(string: NSAttributedString(string: a.headline, attributes: attrs), extrusionDepth: 1.4)
        text.flatness = 0.05
        text.chamferRadius = 0.12
        text.materials = [makeLetterMaterial(a, spec)]
        let letters = SCNNode(geometry: text)
        let (lo, hi) = letters.boundingBox
        letters.pivot = SCNMatrix4MakeTranslation((lo.x + hi.x) / 2, lo.y, 0)
        let width = hi.x - lo.x, height = hi.y - lo.y
        if width > 0, height > 0 {
            let k = min(36 / width, 14 / height)
            letters.scale = SCNVector3(k, k, k)
        }
        letters.position = SCNVector3(0, -9.5, -38)
        scene.rootNode.addChildNode(letters)
    }

    /// Floating specks at many depths: a strong depth cue for parallax.
    private func addDust(_ color: NSColor) {
        var seed: UInt64 = 42
        func rnd() -> CGFloat {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return CGFloat((seed >> 33) % 10_000) / 10_000
        }
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.diffuse.contents = color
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

    func update(_ date: Date) {
        clock.update(date)
    }
}
