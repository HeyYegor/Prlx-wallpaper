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
        let haze = NSColor(calibratedWhite: 0.86, alpha: 1)
        scene.background.contents = haze
        scene.fogColor = haze
        scene.fogStartDistance = 70
        scene.fogEndDistance = 260

        // Camera (projection is overridden every frame by the window controller)
        cameraNode.camera = SCNCamera()
        cameraNode.camera?.zNear = 0.1
        cameraNode.camera?.zFar = 400
        cameraNode.position = SCNVector3(0, 0, 60)
        scene.rootNode.addChildNode(cameraNode)

        // Floor
        let floor = SCNFloor()
        floor.reflectivity = 0.06
        let fm = SCNMaterial()
        fm.diffuse.contents = NSColor(calibratedWhite: 0.9, alpha: 1)
        fm.lightingModel = .physicallyBased
        fm.roughness.contents = 0.5
        floor.materials = [fm]
        let floorNode = SCNNode(geometry: floor)
        floorNode.position = SCNVector3(0, -9.5, 0)
        scene.rootNode.addChildNode(floorNode)

        // Lights
        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.intensity = 500
        ambient.light?.color = NSColor(calibratedWhite: 0.9, alpha: 1)
        scene.rootNode.addChildNode(ambient)

        let sun = SCNNode()
        sun.light = SCNLight()
        sun.light?.type = .directional
        sun.light?.intensity = 1100
        sun.light?.castsShadow = true
        sun.light?.shadowMode = .deferred
        sun.light?.shadowColor = NSColor(white: 0, alpha: 0.35)
        sun.light?.shadowRadius = 8
        sun.eulerAngles = SCNVector3(-0.9, 0.5, 0)
        scene.rootNode.addChildNode(sun)

        // Big headline letters
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont(name: "Times New Roman", size: 4) ?? NSFont.systemFont(ofSize: 4),
            .kern: 2.2
        ]
        let text = SCNText(string: NSAttributedString(string: Config.headline, attributes: attrs),
                           extrusionDepth: 1.0)
        text.flatness = 0.1
        let tm = SCNMaterial()
        tm.lightingModel = .physicallyBased
        tm.diffuse.contents = NSColor(calibratedWhite: 0.16, alpha: 1)
        tm.roughness.contents = 0.45
        text.materials = [tm]
        let letters = SCNNode(geometry: text)
        let (lo, hi) = letters.boundingBox
        letters.pivot = SCNMatrix4MakeTranslation((lo.x + hi.x) / 2, lo.y, 0)
        let width = hi.x - lo.x
        if width > 0 { letters.scale = SCNVector3(26 / width, 26 / width, 26 / width) }
        letters.position = SCNVector3(0, -9.5, -40)
        scene.rootNode.addChildNode(letters)

        // Car and lamp
        let car = CarNode()
        car.position = SCNVector3(-8, -9.5, -12)
        car.eulerAngles.y = 0.45
        scene.rootNode.addChildNode(car)

        lamp.position = SCNVector3(9, -9.5, -22)
        lamp.eulerAngles.y = -0.5
        scene.rootNode.addChildNode(lamp)

        // Clock
        clockAnchor.position = SCNVector3(6, 5, -60)
        scene.rootNode.addChildNode(clockAnchor)
        updateClock(Date())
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
