import SceneKit
import AppKit

/// Desk-lamp character (original design). Hops by itself around the headline; does not react to the user.
final class LampNode: SCNNode {
    private let body = SCNNode()
    private let headPivot = SCNNode()
    private var seed: UInt64 = 7

    override init() {
        super.init()
        addChildNode(body)

        let cream = SCNMaterial()
        cream.lightingModel = .physicallyBased
        cream.diffuse.contents = NSColor(calibratedRed: 0.97, green: 0.95, blue: 0.90, alpha: 1)
        cream.metalness.contents = 0.1
        cream.roughness.contents = 0.22
        let dark = Mat.matte(NSColor(calibratedWhite: 0.12, alpha: 1), roughness: 0.4)
        let inner = SCNMaterial()
        inner.lightingModel = .physicallyBased
        inner.diffuse.contents = NSColor(calibratedWhite: 0.98, alpha: 1)
        inner.roughness.contents = 0.4
        inner.isDoubleSided = true
        let shadeMat = cream.copy() as! SCNMaterial
        shadeMat.isDoubleSided = true

        func node(_ g: SCNGeometry, _ m: SCNMaterial, _ p: SCNVector3 = SCNVector3Zero) -> SCNNode {
            g.materials = [m]
            let n = SCNNode(geometry: g)
            n.position = p
            return n
        }

        // Weighted round base
        body.addChildNode(node(SCNCylinder(radius: 2.2, height: 0.5), cream, SCNVector3(0, 0.25, 0)))
        body.addChildNode(node(SCNCylinder(radius: 1.6, height: 0.55), cream, SCNVector3(0, 0.75, 0)))
        body.addChildNode(node(SCNTorus(ringRadius: 2.2, pipeRadius: 0.08), dark, SCNVector3(0, 0.45, 0)))
        body.addChildNode(node(SCNSphere(radius: 0.55), cream, SCNVector3(0, 1.2, 0)))

        // Two-rod arms (Luxo style), side profile in the z-y plane, leaning back then forward
        func arm(length: CGFloat) -> SCNNode {
            let a = SCNNode()
            for x: CGFloat in [-0.42, 0.42] {
                a.addChildNode(node(SCNCylinder(radius: 0.11, height: length), cream, SCNVector3(x, length / 2, 0)))
            }
            // Spring-like dark band
            a.addChildNode(node(SCNCylinder(radius: 0.2, height: length * 0.3), dark, SCNVector3(0, length * 0.5, 0)))
            return a
        }
        let lower = arm(length: 6)
        lower.position = SCNVector3(0, 1.2, 0)
        lower.eulerAngles.x = -0.55
        body.addChildNode(lower)
        lower.addChildNode(node(SCNSphere(radius: 0.5), cream, SCNVector3(0, 6, 0)))

        let upper = arm(length: 6)
        upper.position = SCNVector3(0, 6, 0)
        upper.eulerAngles.x = 1.45
        lower.addChildNode(upper)
        upper.addChildNode(node(SCNSphere(radius: 0.45), cream, SCNVector3(0, 6, 0)))

        headPivot.position = SCNVector3(0, 6, 0)
        headPivot.eulerAngles.x = 0.35
        upper.addChildNode(headPivot)

        // Dome shade: cone opening toward local +z, with rim, glowing bulb, bright interior
        let shade = node(SCNCone(topRadius: 0.8, bottomRadius: 2.4, height: 3.0), shadeMat, SCNVector3(0, 0, 0.9))
        shade.eulerAngles.x = -.pi / 2
        headPivot.addChildNode(shade)
        let rim = node(SCNTorus(ringRadius: 2.4, pipeRadius: 0.13), cream, SCNVector3(0, 0, 2.4))
        rim.eulerAngles.x = .pi / 2
        headPivot.addChildNode(rim)
        headPivot.addChildNode(node(SCNSphere(radius: 0.9), Mat.glow(NSColor(calibratedRed: 1, green: 0.95, blue: 0.75, alpha: 1)),
                                    SCNVector3(0, 0, 1.7)))
        headPivot.addChildNode(node(SCNSphere(radius: 0.4), cream, SCNVector3(0, 0, -0.3)))
        _ = inner
    }

    required init?(coder: NSCoder) { fatalError("not supported") }

    private func rnd() -> CGFloat {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat((seed >> 33) % 10_000) / 10_000
    }

    /// Starts an endless sequence of hops around the headline area (x -17...17, z -31...-18).
    func startHopping() {
        // Head look-around while resting (independent of the user)
        let a = SCNAction.rotateTo(x: 0.35, y: 0.45, z: 0, duration: 0.7)
        let b = SCNAction.rotateTo(x: 0.15, y: -0.4, z: 0, duration: 0.8)
        let c = SCNAction.rotateTo(x: 0.35, y: 0, z: 0, duration: 0.6)
        for x in [a, b, c] { x.timingMode = .easeInEaseOut }
        headPivot.runAction(.repeatForever(.sequence([.wait(duration: 1.5), a, .wait(duration: 0.6), b, .wait(duration: 0.4), c])))
        hopOnce()
    }

    private func hopOnce() {
        var dx = (-17 + rnd() * 34) - position.x
        var dz = (-31 + rnd() * 13) - position.z
        let len = max(0.001, (dx * dx + dz * dz).squareRoot())
        if len > 12 { dx *= 12 / len; dz *= 12 / len }
        if len < 4 { dx += dx >= 0 ? 4 : -4 }
        let heading = atan2(dx, dz)

        let turn = SCNAction.rotateTo(x: 0, y: heading, z: 0, duration: 0.35, usesShortestUnitArc: true)
        turn.timingMode = .easeInEaseOut

        let crouch = SCNAction.scaleX(to: 1.1, y: 0.78, z: 1.1, duration: 0.16)
        let stretch = SCNAction.scaleX(to: 0.92, y: 1.2, z: 0.92, duration: 0.2)
        let land = SCNAction.scaleX(to: 1.12, y: 0.8, z: 1.12, duration: 0.1)
        let settle = SCNAction.scaleX(to: 1, y: 1, z: 1, duration: 0.25)
        settle.timingMode = .easeOut

        let height: CGFloat = 3.4
        let flight = 0.6
        let up = SCNAction.moveBy(x: 0, y: height, z: 0, duration: flight / 2)
        up.timingMode = .easeOut
        let down = SCNAction.moveBy(x: 0, y: -height, z: 0, duration: flight / 2)
        down.timingMode = .easeIn
        let travel = SCNAction.moveBy(x: dx, y: 0, z: dz, duration: flight)

        let hop = SCNAction.group([.sequence([up, down]), travel,
                                   .run { [weak self] _ in self?.body.runAction(.sequence([stretch])) }])
        let seq = SCNAction.sequence([
            turn,
            .run { [weak self] _ in self?.body.runAction(crouch) },
            .wait(duration: 0.18),
            hop,
            .run { [weak self] _ in self?.body.runAction(.sequence([land, settle])) },
            .wait(duration: 0.8 + Double(rnd()) * 1.8),
            .run { [weak self] _ in self?.hopOnce() }
        ])
        runAction(seq)
    }
}
