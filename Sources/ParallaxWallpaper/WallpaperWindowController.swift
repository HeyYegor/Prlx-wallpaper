import AppKit
import SceneKit
import WallpaperCore

/// Thread-safe holder: tracker writes on main, render threads read.
final class PoseStore {
    private let lock = NSLock()
    private var _pose: HeadPose?
    private var _calibration = Calibration.default
    var pose: HeadPose? {
        get { lock.lock(); defer { lock.unlock() }; return _pose }
        set { lock.lock(); _pose = newValue; lock.unlock() }
    }
    var calibration: Calibration {
        get { lock.lock(); defer { lock.unlock() }; return _calibration }
        set { lock.lock(); _calibration = newValue; lock.unlock() }
    }
}

final class WallpaperWindowController: NSObject, SCNSceneRendererDelegate {
    let window: NSWindow
    private let sceneView: SCNView
    private let wallpaper = WallpaperScene()
    private let store: PoseStore
    private let screenSizeCM: (Double, Double)

    private var blended: HeadPose?
    private var lastTime: TimeInterval = 0
    private var lastClockCheck: TimeInterval = 0

    init(screen: NSScreen, store: PoseStore) {
        self.store = store
        self.screenSizeCM = WallpaperWindowController.physicalSizeCM(of: screen)

        window = NSWindow(contentRect: screen.frame, styleMask: .borderless,
                          backing: .buffered, defer: false, screen: screen)
        window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) + 1)
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        window.ignoresMouseEvents = true
        window.isOpaque = true
        window.hasShadow = false
        window.backgroundColor = .black
        window.isReleasedWhenClosed = false

        sceneView = SCNView(frame: NSRect(origin: .zero, size: screen.frame.size))
        sceneView.autoresizingMask = [.width, .height]
        sceneView.scene = wallpaper.scene
        sceneView.pointOfView = wallpaper.cameraNode
        sceneView.antialiasingMode = .multisampling4X
        sceneView.preferredFramesPerSecond = 60
        sceneView.backgroundColor = .black
        super.init()
        sceneView.delegate = self
        sceneView.isPlaying = true
        window.contentView = sceneView
        window.setFrame(screen.frame, display: true)
        window.orderBack(nil)
    }

    func close() {
        sceneView.isPlaying = false
        sceneView.delegate = nil
        window.orderOut(nil)
        window.contentView = nil
    }

    static func physicalSizeCM(of screen: NSScreen) -> (Double, Double) {
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        if let id = screen.deviceDescription[key] as? CGDirectDisplayID {
            let mm = CGDisplayScreenSize(id)
            if mm.width > 0, mm.height > 0 { return (Double(mm.width) / 10, Double(mm.height) / 10) }
        }
        return (34.5, 22.5)
    }

    // MARK: SCNSceneRendererDelegate

    func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
        let dt = lastTime == 0 ? 1.0 / 60 : min(0.1, time - lastTime)
        lastTime = time
        let cal = store.calibration
        let live = store.pose
        var target = live ?? idlePose(at: time, calibration: cal)
        if live != nil {
            target.x = max(-45, min(45, target.x * cal.motionGain))
            target.y = max(-30, min(30, target.y * cal.motionGain))
        }
        let speed = live != nil ? 12.0 : 2.5
        let k = 1 - exp(-dt * speed)
        let current = (blended ?? target).lerp(to: target, t: k)
        blended = current

        // Camera sits at the eye; the screen plane is z = 0.
        wallpaper.cameraNode.position = SCNVector3(current.x, current.y, max(10, current.z))
        let f = offAxisFrustum(pose: current, screenWidthCM: screenSizeCM.0, screenHeightCM: screenSizeCM.1)
        wallpaper.cameraNode.camera?.projectionTransform = SCNMatrix4(
            m11: CGFloat(2 * f.near / (f.right - f.left)), m12: 0, m13: 0, m14: 0,
            m21: 0, m22: CGFloat(2 * f.near / (f.top - f.bottom)), m23: 0, m24: 0,
            m31: CGFloat((f.right + f.left) / (f.right - f.left)),
            m32: CGFloat((f.top + f.bottom) / (f.top - f.bottom)),
            m33: CGFloat(-(f.far + f.near) / (f.far - f.near)), m34: -1,
            m41: 0, m42: 0, m43: CGFloat(-2 * f.far * f.near / (f.far - f.near)), m44: 0)

        // Lamp looks toward the head position, nudged by gaze.
        let lx = max(-1, min(1, current.x / 40 + current.gazeX * 0.5))
        let ly = max(-1, min(1, current.y / 30 + current.gazeY * 0.5))
        wallpaper.lookAt(gazeX: lx, gazeY: ly)

        if time - lastClockCheck > 1 {
            lastClockCheck = time
            wallpaper.updateClock(Date())
        }
    }
}
