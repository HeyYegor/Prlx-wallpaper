import SceneKit
import AppKit

/// Stylized red race car built from primitives (original design, not a copy of any film asset).
final class CarNode: SCNNode {
    override init() {
        super.init()

        let red = SCNMaterial()
        red.lightingModel = .physicallyBased
        red.diffuse.contents = NSColor(calibratedRed: 0.86, green: 0.07, blue: 0.08, alpha: 1)
        red.metalness.contents = 0.35
        red.roughness.contents = 0.25

        let black = SCNMaterial()
        black.lightingModel = .physicallyBased
        black.diffuse.contents = NSColor(white: 0.06, alpha: 1)
        black.roughness.contents = 0.6

        let white = SCNMaterial()
        white.diffuse.contents = NSColor.white

        let glass = SCNMaterial()
        glass.lightingModel = .physicallyBased
        glass.diffuse.contents = NSColor(calibratedRed: 0.75, green: 0.85, blue: 0.95, alpha: 1)
        glass.metalness.contents = 0.6
        glass.roughness.contents = 0.05

        // Body and cabin
        let bodyGeo = SCNBox(width: 9, height: 1.8, length: 4, chamferRadius: 0.8)
        bodyGeo.materials = [red]
        let body = SCNNode(geometry: bodyGeo)
        body.position = SCNVector3(0, 1.3, 0)
        addChildNode(body)

        let cabinGeo = SCNBox(width: 3.8, height: 1.5, length: 3.4, chamferRadius: 0.7)
        cabinGeo.materials = [glass]
        let cabin = SCNNode(geometry: cabinGeo)
        cabin.position = SCNVector3(-0.4, 2.5, 0)
        addChildNode(cabin)

        let roofGeo = SCNBox(width: 3.4, height: 0.3, length: 3.2, chamferRadius: 0.12)
        roofGeo.materials = [red]
        let roof = SCNNode(geometry: roofGeo)
        roof.position = SCNVector3(-0.4, 3.3, 0)
        addChildNode(roof)

        // Spoiler
        let spoilerGeo = SCNBox(width: 0.9, height: 0.15, length: 4, chamferRadius: 0.05)
        spoilerGeo.materials = [red]
        let spoiler = SCNNode(geometry: spoilerGeo)
        spoiler.position = SCNVector3(-4.4, 3.0, 0)
        addChildNode(spoiler)

        // Wheels
        for (x, z) in [(-3.0, 2.1), (3.0, 2.1), (-3.0, -2.1), (3.0, -2.1)] {
            let wheelGeo = SCNCylinder(radius: 1.0, height: 0.8)
            wheelGeo.materials = [black]
            let wheel = SCNNode(geometry: wheelGeo)
            wheel.eulerAngles.x = .pi / 2
            wheel.position = SCNVector3(x, 1.0, z)
            addChildNode(wheel)
        }

        // Door number disc on both sides
        for z in [2.03, -2.03] {
            let discGeo = SCNCylinder(radius: 0.75, height: 0.05)
            discGeo.materials = [white]
            let disc = SCNNode(geometry: discGeo)
            disc.eulerAngles.x = .pi / 2
            disc.position = SCNVector3(0.5, 1.4, z)
            addChildNode(disc)
        }

        // Headlight stripe
        let lightGeo = SCNBox(width: 0.2, height: 0.4, length: 2.6, chamferRadius: 0.1)
        let yellow = SCNMaterial()
        yellow.emission.contents = NSColor(calibratedRed: 1, green: 0.9, blue: 0.5, alpha: 1)
        lightGeo.materials = [yellow]
        let lights = SCNNode(geometry: lightGeo)
        lights.position = SCNVector3(4.45, 1.6, 0)
        addChildNode(lights)
    }

    required init?(coder: NSCoder) { fatalError("not supported") }
}
