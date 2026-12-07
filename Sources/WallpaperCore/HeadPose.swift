import Foundation

/// Head position in cm relative to the screen center (x right, y up, z = distance in front of screen).
/// Gaze values are in -1...1.
public struct HeadPose: Equatable {
    public var x: Double
    public var y: Double
    public var z: Double
    public var gazeX: Double
    public var gazeY: Double

    public init(x: Double, y: Double, z: Double, gazeX: Double = 0, gazeY: Double = 0) {
        self.x = x; self.y = y; self.z = z; self.gazeX = gazeX; self.gazeY = gazeY
    }

    public func lerp(to other: HeadPose, t: Double) -> HeadPose {
        let k = min(1, max(0, t))
        func m(_ a: Double, _ b: Double) -> Double { a + (b - a) * k }
        return HeadPose(x: m(x, other.x), y: m(y, other.y), z: m(z, other.z),
                        gazeX: m(gazeX, other.gazeX), gazeY: m(gazeY, other.gazeY))
    }
}

/// Maps a detected face to a head pose.
/// Inputs are normalized 0...1 image coordinates as the user sees themselves (mirrored selfie view:
/// moving right increases `faceCenterX`; origin bottom-left, y up, as Vision reports).
public func headPose(faceCenterX: Double,
                     faceCenterY: Double,
                     faceWidth: Double,
                     calibration: Calibration,
                     cameraFOVDegrees: Double = 65,
                     imageAspect: Double = 0.75,
                     cameraOffsetYCM: Double = 0) -> HeadPose {
    let realFaceWidthCM = 15.0
    let halfTan = tan(cameraFOVDegrees * Double.pi / 180 / 2)
    let w = max(faceWidth, 0.02)
    let estimated = realFaceWidthCM / (2 * halfTan * w)
    // Geometric mean of the noisy estimate and the calibrated distance: stable, still monotonic.
    let blended = (estimated * calibration.viewingDistanceCM).squareRoot()
    let z = min(calibration.viewingDistanceCM * 2, max(calibration.viewingDistanceCM * 0.5, blended))
    let nx = (faceCenterX - 0.5) * 2
    let ny = (faceCenterY - 0.5) * 2
    let x = nx * z * halfTan
    let y = ny * z * halfTan * imageAspect - cameraOffsetYCM
    return HeadPose(x: x, y: y, z: z)
}

/// Slow sine sway used when tracking is off or no face is visible.
public func idlePose(at time: Double, calibration: Calibration) -> HeadPose {
    HeadPose(x: 6 * sin(2 * Double.pi * time / 11),
             y: 3 * sin(2 * Double.pi * time / 17),
             z: calibration.viewingDistanceCM)
}
