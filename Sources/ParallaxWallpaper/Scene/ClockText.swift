import SceneKit
import AppKit

enum ClockText {
    static func string(for date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f.string(from: date)
    }

    static func makeNode(for date: Date) -> SCNNode {
        let text = SCNText(string: string(for: date), extrusionDepth: 1.2)
        text.font = NSFont.systemFont(ofSize: 7, weight: .heavy)
        text.flatness = 0.1
        text.chamferRadius = 0.15
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = NSColor.white
        m.roughness.contents = 0.4
        text.materials = [m]
        let node = SCNNode(geometry: text)
        let (lo, hi) = node.boundingBox
        node.pivot = SCNMatrix4MakeTranslation((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, 0)
        return node
    }
}
