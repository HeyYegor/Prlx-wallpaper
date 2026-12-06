import Foundation

public struct Frustum: Equatable {
    public var left, right, bottom, top, near, far: Double
}

/// Window-into-the-world frustum: the screen plane (z = 0) is the window, the eye is at `pose`.
public func offAxisFrustum(pose: HeadPose,
                           screenWidthCM: Double,
                           screenHeightCM: Double,
                           near: Double = 0.1,
                           far: Double = 100) -> Frustum {
    var x = pose.x, y = pose.y, z = pose.z
    if !(x.isFinite && y.isFinite && z.isFinite) { x = 0; y = 0; z = 60 }
    z = max(z, 10)
    let s = near / z
    let w = screenWidthCM.isFinite && screenWidthCM > 0 ? screenWidthCM : 34.5
    let h = screenHeightCM.isFinite && screenHeightCM > 0 ? screenHeightCM : 22.5
    return Frustum(left: (-w / 2 - x) * s,
                   right: (w / 2 - x) * s,
                   bottom: (-h / 2 - y) * s,
                   top: (h / 2 - y) * s,
                   near: near,
                   far: far)
}
