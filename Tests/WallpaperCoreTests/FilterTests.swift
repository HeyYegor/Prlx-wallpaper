import XCTest
@testable import WallpaperCore

final class FilterTests: XCTestCase {
    private func variance(_ xs: [Double]) -> Double {
        let m = xs.reduce(0, +) / Double(xs.count)
        return xs.map { ($0 - m) * ($0 - m) }.reduce(0, +) / Double(xs.count)
    }

    func testFilterReducesJitter() {
        var f = OneEuroFilter()
        var input: [Double] = [], output: [Double] = []
        for i in 0..<120 {
            let x = 1.0 + (i % 2 == 0 ? 0.05 : -0.05)
            input.append(x)
            output.append(f.filter(x, at: Double(i) / 30))
        }
        XCTAssertLessThan(variance(Array(output.dropFirst(10))), variance(Array(input.dropFirst(10))))
    }

    func testFilterFollowsFastMovement() {
        var f = OneEuroFilter(minCutoff: 1.0, beta: 0.05)
        _ = f.filter(0, at: 0)
        var last = 0.0
        for i in 1...10 { last = f.filter(10, at: Double(i) / 30) }
        XCTAssertGreaterThan(last, 9)
    }

    func testResetClearsState() {
        var f = OneEuroFilter()
        _ = f.filter(5, at: 0)
        _ = f.filter(5, at: 0.03)
        f.reset()
        XCTAssertEqual(f.filter(42, at: 10), 42)
    }
}
