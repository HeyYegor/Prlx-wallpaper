import SceneKit
import AppKit

/// Desk-lamp character (original design) that hops and can look toward a point.
final class LampNode: SCNNode {
    private let headPivot = SCNNode()
    private let maxAngle: CGFloat = 35 * .pi / 180

    override init() {
        super.init()

        let grey = SCNMaterial()
        grey.lightingModel = .physicallyBased
        grey.diffuse.contents = NSColor(white: 0.92, alpha: 1)
        grey.roughness.contents = 0.35

        let baseGeo = SCNCylinder(radius: 2.2, height: 0.6)
        baseGeo.materials = [grey]
        let base = SCNNode(geometry: baseGeo)
        base.position = SCNVector3(0, 0.3, 0)
        addChildNode(base)

        func arm(length: CGFloat) -> SCNNode {
            let g = SCNCylinder(radius: 0.22, height: length)
            g.materials = [grey]
            let n = SCNNode(geometry: g)
            n.pivot = SCNMatrix4MakeTranslation(0, -length / 2, 0) // pivot at bottom end
            return n
        }

        let lower = arm(length: 5.5)
        lower.position = SCNVector3(0, 0.6, 0)
        lower.eulerAngles.z = -0.45
        addChildNode(lower)

        let upper = arm(length: 5.5)
        upper.position = SCNVector3(0, 5.5, 0)
        upper.eulerAngles.z = 0.95
        lower.addChildNode(upper)

        headPivot.position = SCNVector3(0, 5.5, 0)
        upper.addChildNode(headPivot)

        let shadeGeo = SCNCone(topRadius: 0.9, bottomRadius: 2.2, height: 2.8)
        shadeGeo.materials = [grey]
        let shade = SCNNode(geometry: shadeGeo)
        shade.eulerAngles.x = -.pi / 2 // opening faces local +z
        headPivot.addChildNode(shade)

        let bulbGeo = SCNSphere(radius: 0.9)
        let glow = SCNMaterial()
        glow.emission.contents = NSColor(calibratedRed: 1, green: 0.95, blue: 0.75, alpha: 1)
        bulbGeo.materials = [glow]
        let bulb = SCNNode(geometry: bulbGeo)
        bulb.position = SCNVector3(0, 0, 1.2)
        headPivot.addChildNode(bulb)

        // Idle hop
        let up = SCNAction.moveBy(x: 0, y: 2.0, z: 0, duration: 0.25)
        up.timingMode = .easeOut
        let down = SCNAction.moveBy(x: 0, y: -2.0, z: 0, duration: 0.25)
        down.timingMode = .easeIn
        runAction(.repeatForever(.sequence([.wait(duration: 2.5), up, down, up, down])))
    }

    required init?(coder: NSCoder) { fatalError("not supported") }

    /// `towardX`/`y` in -1...1 (screen right / up).
    func look(towardX x: Double, y: Double) {
        let cx = CGFloat(max(-1, min(1, x)))
        let cy = CGFloat(max(-1, min(1, y)))
        headPivot.eulerAngles = SCNVector3(-cy * maxAngle, cx * maxAngle, 0)
    }
}
