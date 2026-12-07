import SceneKit
import AppKit
import WallpaperCore

/// A character standing in the scene. Subclasses add parts to `content` and start idle animation.
class HeroNode: SCNNode {
    let content = SCNNode()
    override init() {
        super.init()
        addChildNode(content)
    }
    required init?(coder: NSCoder) { fatalError("not supported") }
    func startIdle() {}
}

enum HeroFactory {
    static func make(_ kind: HeroKind) -> HeroNode {
        switch kind {
        case .raceCar: return RaceCar()
        case .retroCar: return RetroCar()
        case .pickup: return Pickup()
        case .mouse: return MouseHero()
        }
    }
}

// MARK: - Shared car parts

private func shapeNode(_ path: NSBezierPath, depth: CGFloat, chamfer: CGFloat, _ mat: SCNMaterial) -> SCNNode {
    let shape = SCNShape(path: path, extrusionDepth: depth)
    shape.chamferRadius = chamfer
    shape.flatness = 0.02
    shape.materials = [mat]
    let n = SCNNode(geometry: shape)
    let (lo, hi) = n.boundingBox
    n.pivot = SCNMatrix4MakeTranslation(0, 0, (lo.z + hi.z) / 2)
    return n
}

/// Glass pane on both sides of the body.
private func windows(_ path: NSBezierPath, halfDepth: CGFloat) -> SCNNode {
    let g = SCNNode()
    for side: CGFloat in [1, -1] {
        let w = shapeNode(path, depth: 0.05, chamfer: 0, Mat.glass())
        w.position = SCNVector3(0, 0, side * (halfDepth + 0.01))
        g.addChildNode(w)
    }
    return g
}

private func halfDepth(of body: SCNNode) -> CGFloat {
    let (lo, hi) = body.boundingBox
    return (hi.z - lo.z) / 2
}

/// Tire + rim + spokes. Returns the node to spin about its local z axis.
private func wheelNode(radius r: CGFloat, width w: CGFloat, rimColor: NSColor? = nil) -> SCNNode {
    let spin = SCNNode()
    let tireGeo = SCNTorus(ringRadius: r * 0.72, pipeRadius: r * 0.28)
    tireGeo.materials = [Mat.rubber()]
    let tire = SCNNode(geometry: tireGeo)
    tire.eulerAngles.x = .pi / 2
    tire.scale = SCNVector3(1, w / (r * 0.56), 1) // torus axis is local y: scale it to set the tire width
    spin.addChildNode(tire)

    let rimMat = rimColor.map { Mat.paint($0) } ?? Mat.chrome()
    let hubGeo = SCNCylinder(radius: r * 0.55, height: w * 0.75)
    hubGeo.materials = [rimMat]
    let hub = SCNNode(geometry: hubGeo)
    hub.eulerAngles.x = .pi / 2
    spin.addChildNode(hub)

    let capGeo = SCNCylinder(radius: r * 0.16, height: w * 0.85)
    capGeo.materials = [Mat.matte(NSColor(calibratedWhite: 0.25, alpha: 1))]
    let cap = SCNNode(geometry: capGeo)
    cap.eulerAngles.x = .pi / 2
    spin.addChildNode(cap)

    for i in 0..<3 {
        let barGeo = SCNBox(width: r * 1.0, height: r * 0.12, length: w * 0.9, chamferRadius: 0.02)
        barGeo.materials = [Mat.matte(NSColor(calibratedWhite: 0.3, alpha: 1), roughness: 0.4)]
        let bar = SCNNode(geometry: barGeo)
        bar.eulerAngles.z = CGFloat(i) * .pi / 3
        spin.addChildNode(bar)
    }
    return spin
}

private func lightNode(color: NSColor, radius: CGFloat, at p: SCNVector3) -> SCNNode {
    let g = SCNSphere(radius: radius)
    g.materials = [Mat.glow(color)]
    let n = SCNNode(geometry: g)
    n.position = p
    n.scale = SCNVector3(0.55, 1, 1)
    return n
}

private func bumper(length: CGFloat, at p: SCNVector3, width: CGFloat) -> SCNNode {
    let g = SCNBox(width: 0.32, height: 0.4, length: width, chamferRadius: 0.15)
    g.materials = [Mat.chrome()]
    let n = SCNNode(geometry: g)
    n.position = p
    return n
}

private func bounceIdle(_ n: SCNNode, amount: CGFloat = 0.12, period: Double = 0.7) {
    let up = SCNAction.moveBy(x: 0, y: amount, z: 0, duration: period)
    up.timingMode = .easeInEaseOut
    n.runAction(.repeatForever(.sequence([.wait(duration: 2.2), up, up.reversed(), up, up.reversed()])))
}

// MARK: - Race car

final class RaceCar: HeroNode {
    override init() {
        super.init()
        let red = Mat.paint(NSColor(calibratedRed: 0.92, green: 0.05, blue: 0.07, alpha: 1))
        let p = NSBezierPath()
        p.move(to: pt(-4.6, 0.55)); p.line(to: pt(-4.6, 1.9))
        p.curve(pt(-2.2, 2.3), pt(-4.6, 2.3), pt(-3.4, 2.35))
        p.curve(pt(-0.7, 3.7), pt(-1.7, 2.4), pt(-1.3, 3.7))
        p.line(to: pt(0.5, 3.7))
        p.curve(pt(2.3, 2.2), pt(1.4, 3.7), pt(1.8, 2.5))
        p.curve(pt(4.6, 1.6), pt(3.2, 2.1), pt(4.3, 2.2))
        p.line(to: pt(4.6, 0.55)); p.close()
        let body = shapeNode(p, depth: 4.2, chamfer: 0.8, red)
        content.addChildNode(body)
        let hd = halfDepth(of: body)

        let w = NSBezierPath()
        w.move(to: pt(-2.0, 2.45))
        w.curve(pt(-0.85, 3.5), pt(-1.7, 2.8), pt(-1.3, 3.5))
        w.line(to: pt(0.4, 3.5))
        w.curve(pt(2.0, 2.4), pt(1.2, 3.5), pt(1.6, 2.7))
        w.close()
        content.addChildNode(windows(w, halfDepth: hd))

        for x in [-3.0, 3.1] as [CGFloat] {
            for side: CGFloat in [1, -1] {
                let wh = wheelNode(radius: 1.05, width: 0.9)
                wh.position = SCNVector3(x, 1.0, side * (hd - 0.3))
                content.addChildNode(wh)
            }
        }
        content.addChildNode(bumper(length: 0, at: SCNVector3(4.62, 0.85, 0), width: 3.6))
        content.addChildNode(bumper(length: 0, at: SCNVector3(-4.62, 0.85, 0), width: 3.4))
        for side: CGFloat in [1, -1] {
            content.addChildNode(lightNode(color: NSColor(calibratedRed: 1, green: 0.95, blue: 0.7, alpha: 1),
                                           radius: 0.4, at: SCNVector3(4.5, 1.5, side * 1.3)))
            content.addChildNode(lightNode(color: NSColor(calibratedRed: 1, green: 0.1, blue: 0.1, alpha: 1),
                                           radius: 0.3, at: SCNVector3(-4.58, 1.5, side * 1.5)))
            // Door number
            let discGeo = SCNCylinder(radius: 0.9, height: 0.04)
            discGeo.materials = [Mat.matte(.white, roughness: 0.3)]
            let disc = SCNNode(geometry: discGeo)
            disc.eulerAngles.x = .pi / 2
            disc.position = SCNVector3(0.2, 1.35, side * (hd + 0.02))
            content.addChildNode(disc)
            let num = makeTextNode("95", font: NSFont.systemFont(ofSize: 1, weight: .heavy), depth: 0.03,
                                   material: Mat.matte(NSColor(calibratedRed: 0.85, green: 0.05, blue: 0.07, alpha: 1)),
                                   width: 1.1)
            num.position = SCNVector3(0.2, 1.35, side * (hd + 0.06))
            if side < 0 { num.eulerAngles.y = .pi }
            content.addChildNode(num)
            // Spoiler post
            let postGeo = SCNBox(width: 0.12, height: 0.7, length: 0.12, chamferRadius: 0.03)
            postGeo.materials = [Mat.matte(NSColor(calibratedWhite: 0.1, alpha: 1))]
            let post = SCNNode(geometry: postGeo)
            post.position = SCNVector3(-4.3, 2.55, side * 1.3)
            content.addChildNode(post)
        }
        let wingGeo = SCNBox(width: 1.0, height: 0.14, length: 4.0, chamferRadius: 0.06)
        wingGeo.materials = [red]
        let wing = SCNNode(geometry: wingGeo)
        wing.position = SCNVector3(-4.3, 2.95, 0)
        content.addChildNode(wing)
    }
    required init?(coder: NSCoder) { fatalError("not supported") }
    override func startIdle() { bounceIdle(content) }
}

// MARK: - Retro car

final class RetroCar: HeroNode {
    override init() {
        super.init()
        let paint = Mat.paint(NSColor(calibratedRed: 0.98, green: 0.80, blue: 0.14, alpha: 1))
        let p = NSBezierPath()
        p.move(to: pt(-3.8, 0.6)); p.line(to: pt(-3.8, 1.3))
        p.curve(pt(-1.2, 3.9), pt(-3.8, 2.5), pt(-3.0, 3.6))
        p.curve(pt(2.1, 2.4), pt(0.2, 4.2), pt(1.4, 3.4))
        p.curve(pt(3.8, 1.2), pt(2.8, 2.2), pt(3.8, 2.0))
        p.line(to: pt(3.8, 0.6)); p.close()
        let body = shapeNode(p, depth: 4.0, chamfer: 0.9, paint)
        content.addChildNode(body)
        let hd = halfDepth(of: body)

        let w = NSBezierPath()
        w.move(to: pt(-2.6, 2.1))
        w.curve(pt(-1.2, 3.55), pt(-2.5, 2.9), pt(-2.0, 3.45))
        w.curve(pt(1.6, 2.35), pt(-0.1, 3.8), pt(1.0, 3.2))
        w.close()
        content.addChildNode(windows(w, halfDepth: hd))

        for x in [-2.4, 2.5] as [CGFloat] {
            for side: CGFloat in [1, -1] {
                let wh = wheelNode(radius: 0.95, width: 0.8, rimColor: NSColor(calibratedWhite: 0.95, alpha: 1))
                wh.position = SCNVector3(x, 0.95, side * (hd - 0.25))
                content.addChildNode(wh)
            }
        }
        content.addChildNode(bumper(length: 0, at: SCNVector3(3.85, 0.85, 0), width: 3.3))
        content.addChildNode(bumper(length: 0, at: SCNVector3(-3.85, 0.85, 0), width: 3.3))
        for side: CGFloat in [1, -1] {
            let h = SCNSphere(radius: 0.5)
            h.materials = [Mat.glow(NSColor(calibratedRed: 1, green: 0.97, blue: 0.8, alpha: 1))]
            let hn = SCNNode(geometry: h)
            hn.position = SCNVector3(3.35, 2.05, side * 1.35)
            content.addChildNode(hn)
            let rim = SCNTorus(ringRadius: 0.5, pipeRadius: 0.07)
            rim.materials = [Mat.chrome()]
            let rn = SCNNode(geometry: rim)
            rn.eulerAngles.z = .pi / 2
            rn.position = SCNVector3(3.45, 2.0, side * 1.35)
            content.addChildNode(rn)
        }
    }
    required init?(coder: NSCoder) { fatalError("not supported") }
    override func startIdle() {
        bounceIdle(content, amount: 0.18, period: 0.5)
        let squash = SCNAction.scaleX(to: 1.02, y: 0.97, z: 1.02, duration: 1.4)
        squash.timingMode = .easeInEaseOut
        let back = SCNAction.scaleX(to: 1, y: 1, z: 1, duration: 1.4)
        back.timingMode = .easeInEaseOut
        content.runAction(.repeatForever(.sequence([squash, back])))
    }
}

// MARK: - Pickup (sits, then edges forward and back by itself)

final class Pickup: HeroNode {
    private var wheels: [SCNNode] = []
    private let wheelRadius: CGFloat = 1.1

    override init() {
        super.init()
        let paint = Mat.paint(NSColor(calibratedRed: 0.18, green: 0.62, blue: 0.66, alpha: 1))
        let p = NSBezierPath()
        p.move(to: pt(-4.8, 0.6)); p.line(to: pt(-4.8, 2.3)); p.line(to: pt(-0.9, 2.3))
        p.line(to: pt(-0.9, 3.8))
        p.curve(pt(-0.3, 4.1), pt(-0.9, 4.1), pt(-0.6, 4.1))
        p.line(to: pt(1.1, 4.1))
        p.curve(pt(2.0, 3.4), pt(1.5, 4.1), pt(1.7, 3.9))
        p.line(to: pt(2.4, 2.6)); p.line(to: pt(4.8, 2.5))
        p.curve(pt(5.2, 1.8), pt(5.1, 2.5), pt(5.2, 2.2))
        p.line(to: pt(5.2, 0.6)); p.close()
        let body = shapeNode(p, depth: 4.2, chamfer: 0.6, paint)
        content.addChildNode(body)
        let hd = halfDepth(of: body)

        let w = NSBezierPath()
        w.move(to: pt(-0.6, 2.7)); w.line(to: pt(-0.6, 3.75)); w.line(to: pt(1.0, 3.75))
        w.line(to: pt(1.75, 2.7)); w.close()
        content.addChildNode(windows(w, halfDepth: hd))

        // Truck bed floor
        let bedGeo = SCNBox(width: 3.7, height: 0.1, length: 3.6, chamferRadius: 0.02)
        bedGeo.materials = [Mat.matte(NSColor(calibratedRed: 0.35, green: 0.25, blue: 0.18, alpha: 1))]
        let bed = SCNNode(geometry: bedGeo)
        bed.position = SCNVector3(-2.85, 2.32, 0)
        content.addChildNode(bed)

        for x in [-3.2, 3.4] as [CGFloat] {
            for side: CGFloat in [1, -1] {
                let wh = wheelNode(radius: wheelRadius, width: 1.0)
                wh.position = SCNVector3(x, wheelRadius, side * (hd - 0.3))
                content.addChildNode(wh)
                wheels.append(wh)
            }
        }
        content.addChildNode(bumper(length: 0, at: SCNVector3(5.25, 0.95, 0), width: 3.8))
        content.addChildNode(bumper(length: 0, at: SCNVector3(-4.85, 0.95, 0), width: 3.8))
        let grillGeo = SCNBox(width: 0.12, height: 0.8, length: 2.2, chamferRadius: 0.05)
        grillGeo.materials = [Mat.chrome()]
        let grill = SCNNode(geometry: grillGeo)
        grill.position = SCNVector3(5.2, 1.5, 0)
        content.addChildNode(grill)
        for side: CGFloat in [1, -1] {
            content.addChildNode(lightNode(color: NSColor(calibratedRed: 1, green: 0.95, blue: 0.7, alpha: 1),
                                           radius: 0.42, at: SCNVector3(5.1, 1.6, side * 1.55)))
            content.addChildNode(lightNode(color: NSColor(calibratedRed: 1, green: 0.1, blue: 0.1, alpha: 1),
                                           radius: 0.3, at: SCNVector3(-4.85, 1.6, side * 1.6)))
        }
    }
    required init?(coder: NSCoder) { fatalError("not supported") }

    /// Edges forward and back a few centimeters, wheels turning accordingly.
    override func startIdle() {
        let dist: CGFloat = 3.0
        let spinAngle = dist / wheelRadius
        let dur = 3.2
        func leg(_ sign: CGFloat) -> SCNAction {
            let move = SCNAction.moveBy(x: sign * dist, y: 0, z: 0, duration: dur)
            move.timingMode = .easeInEaseOut
            let spin = SCNAction.rotateBy(x: 0, y: 0, z: -sign * spinAngle, duration: dur)
            spin.timingMode = .easeInEaseOut
            for w in wheels { w.runAction(spin) }
            return move
        }
        let cycle = SCNAction.sequence([
            .wait(duration: 2.0),
            .run { [weak self] _ in self?.content.runAction(leg(1)) },
            .wait(duration: dur + 1.8),
            .run { [weak self] _ in self?.content.runAction(leg(-1)) },
            .wait(duration: dur)
        ])
        runAction(.repeatForever(cycle))
    }
}

// MARK: - Mouse

final class MouseHero: HeroNode {
    private let eyes = SCNNode()
    private let tail = SCNNode()
    private var ears: [(SCNNode, CGFloat)] = []

    override init() {
        super.init()
        let fur = Mat.matte(NSColor(calibratedRed: 0.70, green: 0.70, blue: 0.76, alpha: 1), roughness: 0.75)
        let pink = Mat.matte(NSColor(calibratedRed: 1.0, green: 0.62, blue: 0.70, alpha: 1), roughness: 0.5)
        let cream = Mat.matte(NSColor(calibratedRed: 0.96, green: 0.93, blue: 0.88, alpha: 1), roughness: 0.7)
        let shiny = Mat.paint(.black)

        func ball(_ r: CGFloat, _ m: SCNMaterial, _ p: SCNVector3, _ s: SCNVector3 = SCNVector3(1, 1, 1)) -> SCNNode {
            let g = SCNSphere(radius: r)
            g.segmentCount = 40
            g.materials = [m]
            let n = SCNNode(geometry: g)
            n.position = p
            n.scale = s
            return n
        }

        content.addChildNode(ball(1.0, fur, SCNVector3(0, 2.0, 0), SCNVector3(1.7, 1.45, 1.4)))
        content.addChildNode(ball(1.0, cream, SCNVector3(0.6, 1.7, 0), SCNVector3(1.2, 1.1, 1.15)))
        content.addChildNode(ball(1.0, fur, SCNVector3(2.0, 3.3, 0), SCNVector3(1.25, 1.15, 1.1)))
        content.addChildNode(ball(1.0, cream, SCNVector3(3.0, 3.0, 0), SCNVector3(0.95, 0.65, 0.65)))
        content.addChildNode(ball(0.3, pink, SCNVector3(3.85, 3.15, 0)))

        for side: CGFloat in [1, -1] {
            let eye = SCNNode()
            eye.position = SCNVector3(2.8, 0, side * 0.62) // eyes group sits at eye height so blinking squashes in place
            eye.addChildNode(ball(0.24, shiny, SCNVector3(0, 0, 0)))
            eye.addChildNode(ball(0.08, Mat.glow(.white), SCNVector3(0.14, 0.1, side * 0.05)))
            eyes.addChildNode(eye)

            // Ear: outer fur disc + inner pink disc
            let ear = SCNNode()
            ear.position = SCNVector3(1.6, 4.3, side * 1.0)
            ear.eulerAngles.y = side * 0.45
            let outerGeo = SCNCylinder(radius: 1.05, height: 0.16)
            outerGeo.materials = [fur]
            let outer = SCNNode(geometry: outerGeo)
            outer.eulerAngles.x = .pi / 2
            ear.addChildNode(outer)
            let innerGeo = SCNCylinder(radius: 0.66, height: 0.18)
            innerGeo.materials = [pink]
            let inner = SCNNode(geometry: innerGeo)
            inner.eulerAngles.x = .pi / 2
            inner.position = SCNVector3(0, 0, side * 0.03)
            ear.addChildNode(inner)
            content.addChildNode(ear)
            ears.append((ear, side))

            // Feet
            content.addChildNode(ball(0.5, cream, SCNVector3(1.2, 0.35, side * 0.9), SCNVector3(1.3, 0.6, 0.9)))
            content.addChildNode(ball(0.5, cream, SCNVector3(-1.0, 0.35, side * 1.0), SCNVector3(1.3, 0.6, 0.9)))

            // Whiskers
            for k in -1...1 {
                let g = SCNCylinder(radius: 0.018, height: 1.4)
                g.materials = [Mat.matte(NSColor(calibratedWhite: 0.2, alpha: 1))]
                let wn = SCNNode(geometry: g)
                wn.eulerAngles = SCNVector3(0, side * 0.5, .pi / 2 + CGFloat(k) * 0.3)
                wn.position = SCNVector3(3.55, 3.0 + CGFloat(k) * 0.12, side * 0.7)
                content.addChildNode(wn)
            }
        }
        eyes.position = SCNVector3(0, 3.75, 0)
        content.addChildNode(eyes)

        // Tail: chain of spheres curving up and back
        tail.position = SCNVector3(-2.4, 1.4, 0)
        for i in 0..<12 {
            let t = CGFloat(i) / 11
            let n = ball(0.2 * (1 - 0.4 * t), pink,
                         SCNVector3(-0.45 * CGFloat(i), 0.9 * sin(t * 2.6), 0.45 * sin(t * 5)))
            tail.addChildNode(n)
        }
        content.addChildNode(tail)
    }
    required init?(coder: NSCoder) { fatalError("not supported") }

    override func startIdle() {
        // Breathing
        let inhale = SCNAction.scaleX(to: 1, y: 1.03, z: 1, duration: 1.2)
        inhale.timingMode = .easeInEaseOut
        let exhale = SCNAction.scaleX(to: 1, y: 1, z: 1, duration: 1.2)
        exhale.timingMode = .easeInEaseOut
        content.runAction(.repeatForever(.sequence([inhale, exhale])))

        // Tail sway
        let l = SCNAction.rotateTo(x: 0, y: 0.35, z: 0, duration: 0.9)
        let r = SCNAction.rotateTo(x: 0, y: -0.35, z: 0, duration: 0.9)
        l.timingMode = .easeInEaseOut; r.timingMode = .easeInEaseOut
        tail.runAction(.repeatForever(.sequence([l, r])))

        // Blink
        let close = SCNAction.scaleX(to: 1, y: 0.08, z: 1, duration: 0.07)
        let open = SCNAction.scaleX(to: 1, y: 1, z: 1, duration: 0.1)
        eyes.runAction(.repeatForever(.sequence([.wait(duration: 3.2), close, open, .wait(duration: 0.4), close, open])))

        // Ear flicks (alternating)
        for (i, (ear, side)) in ears.enumerated() {
            let flick = SCNAction.rotateBy(x: 0, y: side * 0.3, z: 0, duration: 0.08)
            ear.runAction(.repeatForever(.sequence([.wait(duration: 2.5 + Double(i) * 1.3),
                                                    flick, flick.reversed()])))
        }
    }
}
