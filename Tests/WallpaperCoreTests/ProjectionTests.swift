import XCTest
@testable import WallpaperCore

final class ProjectionTests: XCTestCase {
    private func f(_ p: HeadPose) -> Frustum { offAxisFrustum(pose: p, screenWidthCM: 30, screenHeightCM: 19) }

    func testCenteredHeadGivesSymmetricFrustum() {
        let fr = f(HeadPose(x: 0, y: 0, z: 60))
        XCTAssertEqual(fr.left, -fr.right, accuracy: 1e-12)
        XCTAssertEqual(fr.bottom, -fr.top, accuracy: 1e-12)
    }

    func testHeadRightShiftsFrustumLeft() {
        let c = f(HeadPose(x: 0, y: 0, z: 60))
        let r = f(HeadPose(x: 10, y: 0, z: 60))
        XCTAssertLessThan(r.left, c.left)
        XCTAssertLessThan(r.right, c.right)
    }

    func testCloserHeadWidensFrustum() {
        let close = f(HeadPose(x: 0, y: 0, z: 30))
        let far = f(HeadPose(x: 0, y: 0, z: 90))
        XCTAssertGreaterThan(close.right - close.left, far.right - far.left)
    }

    func testZeroDistanceStaysFinite() {
        let fr = f(HeadPose(x: 0, y: 0, z: 0))
        for v in [fr.left, fr.right, fr.bottom, fr.top] { XCTAssertTrue(v.isFinite) }
    }

    func testNaNPoseFallsBackToCentered() {
        let fr = f(HeadPose(x: .nan, y: 1, z: 60))
        XCTAssertEqual(fr, f(HeadPose(x: 0, y: 0, z: 60)))
    }
}
