# Parallax Wallpaper Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A macOS menu bar app that renders a procedural 3D Cars-style diorama as a live desktop wallpaper whose perspective follows the user's head (camera) with gaze-driven secondary effects.

**Architecture:** A Swift Package with two targets. `WallpaperCore` holds pure, unit-tested logic (filtering, off-axis projection math, calibration model, pose mapping). `ParallaxWallpaper` (executable, AppKit) holds the UI/OS glue: menu bar item, desktop-level windows, SceneKit scene, AVFoundation+Vision face tracker. Tracker publishes a smoothed `HeadPose`; the camera controller turns it into an off-axis projection each frame.

**Tech Stack:** Swift 5.9+, macOS 14+, AppKit, SceneKit, AVFoundation, Vision, XCTest, Swift Package Manager (opened in Xcode).

**Spec:** `/home/user/ParallaxWallpaper/docs/design.md`

## Global Constraints

- Native macOS app, Swift, opened/run from Xcode (a Swift Package, no .xcodeproj needed).
- SceneKit (not RealityKit); Vision `VNDetectFaceLandmarksRequest` on `AVCaptureSession` frames at ~30 fps.
- Head position smoothed with a One Euro filter; gaze heavily smoothed and low-weight.
- Scene is original: red race car, Luxo-style lamp, big 3D letters (default word `WALLPAPER`, a constant the user can edit), live HH:mm clock. No Pixar/Cars assets, names or logos.
- Wallpaper window: borderless, desktop level (below icons), ignores mouse, joins all Spaces.
- Menu bar toggle for camera; camera off or no face → gentle idle sway. Camera session must be fully stopped when toggled off.
- Calibration: screen picker + viewing distance slider, default 60 cm, stored in `UserDefaults`.
- Supports built-in and external display. 60 fps target, camera frames processed on-device only, nothing stored or sent.
- `Info.plist` / launch config must carry `NSCameraUsageDescription`.
- The author cannot compile Swift in the authoring environment; the user builds on their Mac. Keep code simple and conventional to minimize first-build errors.

## Review Focus

1. Face lost mid-use (user leaves, covers camera): pose must ease back to idle sway, never freeze or jump. (Task 2, Task 5)
2. Extreme/degenerate poses (face at screen edge, very close, distance ≈ 0): projection must stay finite, no NaN/inf. (Task 3)
3. Display change (external monitor plugged/unplugged, resolution change): windows rebuild without crash and the calibrated screen falls back to main. (Task 6)
4. Camera permission denied or no camera: app still runs in idle sway and the menu shows the state. (Task 5)
5. Toggle camera off/on rapidly: no leaked sessions, no duplicate capture. (Task 5)

---

### Task 1: Package skeleton and settings model

**Files:**
- Create: `Package.swift`, `Sources/WallpaperCore/Calibration.swift`, `Tests/WallpaperCoreTests/CalibrationTests.swift`

**Interfaces:**
- Produces: `struct Calibration: Codable, Equatable { var screenIndex: Int; var viewingDistanceCM: Double; static let `default`: Calibration; static func load(from: UserDefaults) -> Calibration; func save(to: UserDefaults) }`. Defaults: `screenIndex = 0`, `viewingDistanceCM = 60`. `load` clamps distance to 25...150.

- [ ] **Step 1:** `git init`; write `Package.swift` with targets `WallpaperCore` (library), `ParallaxWallpaper` (executable, depends on core), `WallpaperCoreTests`; platforms `.macOS(.v14)`.
- [ ] **Step 2:** Write tests `testDefaultsAre60cmScreenZero`, `testRoundTripThroughUserDefaults` (use `UserDefaults(suiteName:)`), `testLoadClampsDistance` (stored 5 → 25, 900 → 150).
- [ ] **Step 3:** Run `swift test` — expect FAIL (type missing).
- [ ] **Step 4:** Implement `Calibration` as above (JSON-encode under key `"calibration"`).
- [ ] **Step 5:** Run `swift test` — expect PASS. Commit `feat: package skeleton and calibration model`.

### Task 2: One Euro filter and head-pose mapping

**Files:**
- Create: `Sources/WallpaperCore/OneEuroFilter.swift`, `Sources/WallpaperCore/HeadPose.swift`, `Tests/WallpaperCoreTests/FilterTests.swift`, `Tests/WallpaperCoreTests/HeadPoseTests.swift`

**Interfaces:**
- Produces:
  - `struct OneEuroFilter { init(minCutoff: Double = 1.0, beta: Double = 0.02, dCutoff: Double = 1.0); mutating func filter(_ x: Double, at t: Double) -> Double; mutating func reset() }`
  - `struct HeadPose: Equatable { var x: Double; var y: Double; var z: Double; var gazeX: Double; var gazeY: Double }` — `x,y,z` in cm relative to screen center (x right, y up, z = distance in front of screen); gaze in -1...1.
  - `func headPose(faceCenterX: Double, faceCenterY: Double, faceWidth: Double, calibration: Calibration, cameraFOVDegrees: Double = 65) -> HeadPose` — inputs normalized 0...1 image coords (origin bottom-left, as Vision), `faceWidth` normalized. Distance estimated from `faceWidth` with an assumed real face width of 15 cm, then x/y derived by projecting through the FOV, mirrored so moving right moves `x` positive from the user's view.
  - `func idlePose(at time: Double, calibration: Calibration) -> HeadPose` — slow sine sway: x ±6 cm (period 11 s), y ±3 cm (period 17 s), z = viewing distance.

- [ ] **Step 1:** Tests: `testFilterReducesJitter` (constant 1.0 + ±0.05 noise → output variance lower than input), `testFilterFollowsFastMovement` (step from 0 to 10 reaches > 9 within 10 samples at 30 Hz), `testResetClearsState`, `testCenteredFaceMapsToXYZero`, `testWiderFaceMeansCloser` (z smaller for larger faceWidth), `testRightSideFaceGivesPositiveX`, `testIdlePoseStaysInBounds` (sample 0...100 s, |x| ≤ 6.01, |y| ≤ 3.01, z == distance).
- [ ] **Step 2:** `swift test` — FAIL.
- [ ] **Step 3:** Implement per signatures (standard One Euro algorithm; `headPose` with `faceWidth` floored at 0.02 to avoid divide-by-zero).
- [ ] **Step 4:** `swift test` — PASS. Commit `feat: filtering and head pose mapping`.

### Task 3: Off-axis projection math

**Files:**
- Create: `Sources/WallpaperCore/OffAxisProjection.swift`, `Tests/WallpaperCoreTests/ProjectionTests.swift`

**Interfaces:**
- Consumes: `HeadPose`
- Produces: `struct Frustum: Equatable { var left, right, bottom, top, near, far: Double }`; `func offAxisFrustum(pose: HeadPose, screenWidthCM: Double, screenHeightCM: Double, near: Double = 0.1, far: Double = 100) -> Frustum` — standard window-into-world frustum: edges = screen edges relative to eye, scaled by `near / z`, with `z` clamped to ≥ 10 cm; non-finite input yields the centered frustum for z = 60.

- [ ] **Step 1:** Tests: `testCenteredHeadGivesSymmetricFrustum` (left == -right, bottom == -top), `testHeadRightShiftsFrustumLeft` (pose.x > 0 → left/right both decrease), `testCloserHeadWidensFrustum` (z 30 vs 90: wider at 30), `testZeroDistanceStaysFinite` (z = 0 → all fields finite), `testNaNPoseFallsBackToCentered`.
- [ ] **Step 2:** `swift test` — FAIL. **Step 3:** implement. **Step 4:** PASS. Commit `feat: off-axis frustum`.

### Task 4: Procedural SceneKit scene

**Files:**
- Create: `Sources/ParallaxWallpaper/Scene/SceneBuilder.swift`, `Sources/ParallaxWallpaper/Scene/CarNode.swift`, `Sources/ParallaxWallpaper/Scene/LampNode.swift`, `Sources/ParallaxWallpaper/Scene/ClockText.swift`, `Sources/ParallaxWallpaper/Config.swift`

**Interfaces:**
- Produces:
  - `enum Config { static let headline = "WALLPAPER" }`
  - `final class WallpaperScene { let scene: SCNScene; let cameraNode: SCNNode; let lamp: LampNode; init(); func updateClock(_ date: Date); func lookAt(gazeX: Double, gazeY: Double) }`
  - `final class LampNode: SCNNode { func look(towardX: Double, y: Double) }` — rotates head toward gaze, clamped ±35°.
  - `final class CarNode: SCNNode` — red body (box + rounded cabin from `SCNCapsule`/`SCNBox` with chamfer), 4 black cylinder wheels, white number "95" disc on doors, glossy material.
  - `ClockText.makeNode(for: Date) -> SCNNode` — extruded `SCNText` HH:mm, white, large.

- [ ] **Step 1:** Build a soft grey-white infinite studio floor (large plane, gradient material), `SCNLight` omni + ambient, fog, headline letters (`SCNText` extruded, spaced out, dark serif, standing on the floor in the mid-ground), car at left foreground, lamp mid-right, clock large in top-right of the back plane. Camera at z = 60 units facing -z, units = cm of the virtual window.
- [ ] **Step 2:** Idle animation: lamp hop loop (`SCNAction` repeatForever).
- [ ] **Step 3 (verify):** Temporary debug: add a throwaway `main.swift` path that opens a normal 960×600 `SCNView` window with the scene and orbit camera allowed (`allowsCameraControl = true`). Run on Mac, confirm all pieces are visible and plausible. Remove the debug path in Task 6. Commit `feat: procedural scene`.

### Task 5: Face tracker (camera, Vision, gaze)

**Files:**
- Create: `Sources/ParallaxWallpaper/Tracking/FaceTracker.swift`

**Interfaces:**
- Consumes: `HeadPose`, `headPose(...)`, `OneEuroFilter`, `Calibration`
- Produces: `final class FaceTracker: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate { var onPose: ((HeadPose?) -> Void)?; var onStatus: ((TrackerStatus) -> Void)?; var calibration: Calibration; func start(); func stop() }` and `enum TrackerStatus { case off, running, noFace, permissionDenied, noCamera }`. `onPose(nil)` fires when no face has been seen for 0.5 s.

- [ ] **Step 1:** `start()` requests camera permission (`AVCaptureDevice.requestAccess`), sets status `.permissionDenied` / `.noCamera` when applicable, otherwise builds one `AVCaptureSession` (low preset, `.vga640x480`, front/built-in camera) with a video data output on a private serial queue; guard against double start (ignore if already running).
- [ ] **Step 2:** In the delegate, run `VNDetectFaceLandmarksRequest` per frame; take the largest face; compute pose via `headPose` using filtered center/width (one `OneEuroFilter` per channel); estimate gaze from pupil center relative to the eye contour bounding box, averaged over both eyes, smoothed with a slow filter (`minCutoff: 0.3`). Dispatch results to main queue.
- [ ] **Step 3:** `stop()` calls `stopRunning()`, removes inputs/outputs, resets filters, sets status `.off`, and emits `onPose(nil)`. Calling `stop()` then `start()` immediately must yield exactly one session.
- [ ] **Step 4 (verify on Mac):** Temporary print of pose in the debug window; confirm moving head left/right/forward changes x/z in the right directions and covering the camera yields `onPose(nil)` within ~0.5 s. Commit `feat: face tracker`.

### Task 6: Wallpaper windows, camera controller, menu bar, settings

**Files:**
- Create: `Sources/ParallaxWallpaper/main.swift` (replace debug path), `Sources/ParallaxWallpaper/AppDelegate.swift`, `Sources/ParallaxWallpaper/WallpaperWindowController.swift`, `Sources/ParallaxWallpaper/SettingsWindow.swift`, `Sources/ParallaxWallpaper/Info.plist`

**Interfaces:**
- Consumes: everything above.
- Produces: runnable app.

- [ ] **Step 1:** `WallpaperWindowController(screen: NSScreen)` — borderless `NSWindow` with frame = `screen.frame`, `level = .init(Int(CGWindowLevelForKey(.desktopWindow)) + 1)`, `ignoresMouseEvents = true`, `collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]`, contains `SCNView` (60 fps, antialiasing 4x, `rendersContinuously`). Each frame (`SCNSceneRendererDelegate.willRenderScene`) takes the current pose (live, or `idlePose` when tracker has none), computes `offAxisFrustum` using the screen's physical size (from `CGDisplayScreenSize`, fallback 34.5 × 22.5 cm), and sets a custom `projectionTransform` plus camera position offset by pose.
- [ ] **Step 2:** `AppDelegate` — `NSStatusItem` with menu: "Camera tracking" (checkmark toggle, persisted), status line (from `TrackerStatus`), "Settings…", "Quit". Accessory activation policy (no Dock icon). Updates the scene clock every 30 s and lamp gaze from pose.
- [ ] **Step 3:** Settings window — popup of `NSScreen.screens` by name, slider 25–150 cm with live value label; writes `Calibration` and applies immediately (move the wallpaper window to the chosen screen's tracker mapping; every screen still gets a window).
- [ ] **Step 4:** Observe `NSApplication.didChangeScreenParametersNotification`: rebuild windows for current screens; clamp `screenIndex` to `NSScreen.screens.indices`, falling back to 0.
- [ ] **Step 5:** Add `NSCameraUsageDescription` ("Used on-device to move the wallpaper with your head. Nothing is saved or sent.") via Info.plist embedded with linker settings `-sectcreate __TEXT __info_plist` in `Package.swift`.
- [ ] **Step 6 (verify on Mac):** Run from Xcode. Check: wallpaper sits behind icons and doesn't steal clicks; parallax follows head; toggling the menu item stops the camera light; unplug/plug an external display without a crash; deny camera permission → idle sway and status line says so. Commit `feat: wallpaper app`.

### Task 7: README and handoff

**Files:**
- Create: `README.md`

- [ ] **Step 1:** Write short README: open `Package.swift` in Xcode, select the `ParallaxWallpaper` scheme, Run; grant camera permission; where to change `Config.headline`; known limits (external-monitor geometry is approximate, gaze is rough). Commit `docs: readme`.

---

## Self-review notes

- Spec coverage: native Xcode app (T1/T6), head + gaze (T2/T5/T6), procedural scene with car/lamp/letters/clock (T4), menu bar toggle + idle sway (T5/T6), calibration + two displays (T1/T6), privacy/camera stop (T5), README (T7). No gaps.
- Type consistency: `HeadPose`, `Calibration`, `Frustum`, `TrackerStatus`, `WallpaperScene` names are identical across tasks.
- Core logic is unit-tested (T1–T3); OS/graphics tasks (T4–T6) are verified by explicit run-on-Mac checks because they cannot be tested in this environment.
