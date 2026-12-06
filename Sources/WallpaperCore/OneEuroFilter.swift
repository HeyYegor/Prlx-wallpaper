import Foundation

/// One Euro filter (Casiez et al.): low jitter when still, low lag when moving fast.
public struct OneEuroFilter {
    public var minCutoff: Double
    public var beta: Double
    public var dCutoff: Double
    private var xPrev: Double?
    private var dxPrev: Double = 0
    private var tPrev: Double?

    public init(minCutoff: Double = 1.0, beta: Double = 0.02, dCutoff: Double = 1.0) {
        self.minCutoff = minCutoff
        self.beta = beta
        self.dCutoff = dCutoff
    }

    private static func alpha(cutoff: Double, dt: Double) -> Double {
        let tau = 1.0 / (2.0 * Double.pi * cutoff)
        return 1.0 / (1.0 + tau / dt)
    }

    public mutating func filter(_ x: Double, at t: Double) -> Double {
        guard let xp = xPrev, let tp = tPrev, t > tp else {
            xPrev = x
            tPrev = t
            dxPrev = 0
            return x
        }
        let dt = t - tp
        let dx = (x - xp) / dt
        let aD = OneEuroFilter.alpha(cutoff: dCutoff, dt: dt)
        let dxHat = aD * dx + (1 - aD) * dxPrev
        let cutoff = minCutoff + beta * abs(dxHat)
        let a = OneEuroFilter.alpha(cutoff: cutoff, dt: dt)
        let xHat = a * x + (1 - a) * xp
        xPrev = xHat
        dxPrev = dxHat
        tPrev = t
        return xHat
    }

    public mutating func reset() {
        xPrev = nil
        tPrev = nil
        dxPrev = 0
    }
}
