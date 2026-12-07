# Parallax Wallpaper

A macOS menu bar app that draws a stylized 3D diorama (red race car, desk lamp, big letters, live clock)
as your desktop wallpaper. Your laptop camera tracks your head, so the scene moves like a window into 3D.

## Run
1. Open `Package.swift` in Xcode (File → Open).
2. Select the `ParallaxWallpaper` scheme and press Run.
3. Click the eye icon in the menu bar → **Camera tracking** and allow camera access.
4. **Settings…** lets you pick the screen you sit in front of and your viewing distance.

## Customize
- Everything (design, character, clock, big word, font, colour, brightness, motion strength) is in the menu bar eye icon → Settings…
- Scene code: `Sources/ParallaxWallpaper/Scene/`.

## Tests
`swift test` runs the unit tests for the core math (filter, head pose, projection, calibration).

## Notes
- Camera frames are processed on-device only; nothing is stored or sent. Camera off = gentle idle sway.
- External monitors: the camera is not centered on them, so the geometry is approximate.
- Gaze from a webcam is rough; it only nudges the lamp.
- If Xcode reports a missing camera usage description, make sure the Info.plist linker flag in
  `Package.swift` resolves.
