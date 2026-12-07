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
    private let lock = NSLock()
    private var _wallpaper: WallpaperScene
    private var wallpaper: WallpaperScene { lock.lock(); defer { lock.unlock() }; return _wallpaper }
    private let store: PoseStore
    private let screenSizeCM: (Double, Double)

    private var blended: HeadPose?
    private var lastTime: TimeInterval = 0

    init(screen: NSScreen, store: PoseStore, appearance: Appearance) {
        self.store = store
        self._wallpaper = WallpaperScene(appearance: appearance)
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
        sceneView.scene = _wallpaper.scene
        sceneView.pointOfView = _wallpaper.cameraNode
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

    /// Swaps in a freshly built scene for new appearance settings.
    func apply(appearance: Appearance) {
        let fresh = WallpaperScene(appearance: appearance)
        lock.lock(); _wallpaper = fresh; lock.unlock()
        sceneView.scene = fresh.scene
        sceneView.pointOfView = fresh.cameraNode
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
        let wp = wallpaper
        let dt = lastTime == 0 ? 1.0 / 60 : min(0.1, time - lastTime)
        lastTime = time
        let cal = store.calibration
        let live = store.pose

        // The virtual camera distance is fixed, so the effect does not depend on how far you sit.
        // Head angle (offset / distance) drives the camera, multiplied by the motion strength.
        let virtualZ = 45.0
        var target: HeadPose
        if let live = live {
            let z = max(10, live.z)
            let zoom = min(1.25, max(0.8, z / 60))
            target = HeadPose(x: max(-45, min(45, live.x / z * virtualZ * cal.motionGain)),
                              y: max(-30, min(30, live.y / z * virtualZ * cal.motionGain)),
                              z: virtualZ * zoom)
        } else {
            target = idlePose(at: time, calibration: cal)
            target.z = virtualZ
        }
        let speed = live != nil ? 12.0 : 2.5
        let current = (blended ?? target).lerp(to: target, t: 1 - exp(-dt * speed))
        blended = current

        // Camera sits at the eye; the screen plane is z = 0.
        wp.cameraNode.position = SCNVector3(current.x, current.y, max(10, current.z))
        let f = offAxisFrustum(pose: current, screenWidthCM: screenSizeCM.0, screenHeightCM: screenSizeCM.1)
        wp.cameraNode.camera?.projectionTransform = SCNMatrix4(
            m11: CGFloat(2 * f.near / (f.right - f.left)), m12: 0, m13: 0, m14: 0,
            m21: 0, m22: CGFloat(2 * f.near / (f.top - f.bottom)), m23: 0, m24: 0,
            m31: CGFloat((f.right + f.left) / (f.right - f.left)),
            m32: CGFloat((f.top + f.bottom) / (f.top - f.bottom)),
            m33: CGFloat(-(f.far + f.near) / (f.far - f.near)), m34: -1,
            m41: 0, m42: 0, m43: CGFloat(-2 * f.far * f.near / (f.far - f.near)), m44: 0)

        wp.update(Date())
    }
}
