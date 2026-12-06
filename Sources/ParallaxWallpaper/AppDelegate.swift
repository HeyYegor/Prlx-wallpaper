import AppKit
import WallpaperCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let store = PoseStore()
    private let tracker = FaceTracker()
    private var controllers: [WallpaperWindowController] = []
    private var statusItem: NSStatusItem!
    private let toggleItem = NSMenuItem(title: "Camera tracking", action: #selector(toggleCamera), keyEquivalent: "")
    private let statusLine = NSMenuItem(title: TrackerStatus.off.label, action: nil, keyEquivalent: "")
    private var settings: SettingsWindowController?
    private var calibration = Calibration.load()
    private let enabledKey = "cameraEnabled"

    func applicationDidFinishLaunching(_ notification: Notification) {
        clampCalibration()
        store.calibration = calibration
        tracker.calibration = calibration

        tracker.onPose = { [weak self] pose in self?.store.pose = pose }
        tracker.onStatus = { [weak self] status in self?.statusLine.title = status.label }

        buildMenu()
        rebuildWindows()
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)

        if UserDefaults.standard.bool(forKey: enabledKey) { setCamera(on: true) }
    }

    func applicationWillTerminate(_ notification: Notification) {
        tracker.stop()
    }

    private func buildMenu() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.image = NSImage(systemSymbolName: "eye", accessibilityDescription: "Parallax Wallpaper")
        let menu = NSMenu()
        toggleItem.target = self
        menu.addItem(toggleItem)
        menu.addItem(statusLine)
        menu.addItem(.separator())
        let s = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        s.target = self
        menu.addItem(s)
        menu.addItem(NSMenuItem(title: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        statusItem.menu = menu
    }

    private func setCamera(on: Bool) {
        UserDefaults.standard.set(on, forKey: enabledKey)
        toggleItem.state = on ? .on : .off
        if on { tracker.start() } else { tracker.stop() }
    }

    @objc private func toggleCamera() {
        setCamera(on: toggleItem.state != .on)
    }

    @objc private func openSettings() {
        if settings == nil {
            settings = SettingsWindowController(calibration: calibration) { [weak self] c in
                guard let self = self else { return }
                self.calibration = c
                c.save()
                self.store.calibration = c
                self.tracker.calibration = c
            }
        }
        settings?.show()
    }

    @objc private func screensChanged() {
        clampCalibration()
        rebuildWindows()
        settings?.refresh()
    }

    private func clampCalibration() {
        let maxIndex = max(0, NSScreen.screens.count - 1)
        if calibration.screenIndex > maxIndex {
            calibration.screenIndex = 0
            calibration.save()
        }
    }

    private func rebuildWindows() {
        controllers.forEach { $0.close() }
        controllers = NSScreen.screens.map { WallpaperWindowController(screen: $0, store: store) }
    }
}
