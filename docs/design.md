# Parallax Wallpaper: Design

Date: 2026-12-06

## Intent and why
A live macOS wallpaper that behaves like a window into a 3D scene. The MacBook camera tracks the user's head (and gaze), and the scene's perspective shifts to match. Inspiration: a video of a desktop showing a Pixar/Cars-style diorama (red race car, a lamp, big 3D letters, big clock) that reacts to viewing angle. The user wants to recreate that feel on a MacBook Pro (M5).

## Goals
- Native macOS app, built and run from Xcode (user has Xcode).
- True 3D parallax: the camera moves with the head using an off-axis projection, so the screen feels like a window.
- Head tracking is the main driver; gaze drives secondary effects (e.g. the lamp looks where the user looks).
- Procedural stylized scene built in code: red race car, Luxo-style lamp, big 3D letters, live clock, soft studio floor and lighting.
- Menu bar item with an on/off switch for the camera. When off (or no face found), the scene does a gentle idle sway.
- Works on the built-in display and an external monitor, with a one-time calibration (which screen the user sits in front of, approximate viewing distance).
- Smooth on M5 (60 fps target, low CPU/GPU load), camera frames processed on-device only.

## Non-goals
- No Pixar or Cars assets, names or logos copied. Scene is an original lookalike.
- No multi-screen perspective sets beyond the two supported display cases in v1.
- No Mac App Store distribution, no sandbox hardening in v1.
- Not film-quality models.

## Anti-goals (failure even if it technically works)
- Jittery or laggy parallax that causes eye strain or nausea.
- Camera running when the user switched it off.
- Wallpaper covering desktop icons or stealing clicks/focus.
- High battery drain.

## Constraints
- Camera permission (NSCameraUsageDescription) required.
- Wallpaper window must sit at desktop level, below icons, ignore mouse events, join all Spaces.
- Laptop camera is above the built-in screen; on an external monitor the geometry is approximate, hence calibration.
- Gaze from a webcam is noisy; use it only for low-weight effects, heavily smoothed.
- Code is written in a Linux container and cannot be compiled or run there, so it is untested until the user builds it on the Mac.

## Approaches considered
1. **SceneKit/RealityKit scene + Vision face tracking (chosen by user).** True 3D, simple window management, easy on M5. Trade-off: stylized primitives, not film-quality.
2. Metal shader with depth layers. Lightest on battery, most code, hardest to tweak.
3. Three.js in an embedded web view. Prototypable here, but heavier on battery and awkward camera bridging.

## Decisions made with the user
- Native app, Xcode, Swift.
- Approach 1, procedural scene.
- Head tracking + gaze tracking; menu bar camera toggle.
- Built-in + external monitor.
- Lettering and clock like the video.

## My calls (not yet confirmed by the user)
- SceneKit rather than RealityKit (simpler for a custom off-axis camera and a desktop-level window). Builder may switch if RealityKit proves easier.
- Vision (VNDetectFaceLandmarksRequest) on AVCaptureSession frames at ~30 fps; head position from face bounding box center and size (depth), smoothed with a One Euro filter. Gaze approximated from pupil position relative to eye contours.
- Letters spell a user-configurable word; default "PIXAR"-style placeholder text is replaced by an original word ("WALLPAPER") unless the user changes it in a config constant.
- Clock shows local time, HH:mm, updated each minute, as 3D text in the scene.
- Calibration: simple settings window with screen picker and viewing-distance slider (default 60 cm), stored in UserDefaults.
- Idle sway: slow sine-based camera drift when tracking is off.

## Structure (for the builder)
- `App` (menu bar item, settings window, lifecycle)
- `WallpaperWindow` (borderless NSWindow at desktop level, per selected screen)
- `SceneBuilder` (car, lamp, letters, clock, lights, floor)
- `FaceTracker` (AVCapture + Vision, filtering, publishes head pose and gaze)
- `ParallaxCamera` (off-axis projection from head position and screen size)
- `Settings` (calibration, toggle persistence)

## Left to the builder
- Exact geometry and materials of the car and lamp.
- Filter tuning, lighting, colours.
- Project format (Swift Package vs .xcodeproj).
