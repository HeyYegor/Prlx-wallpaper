import XCTest
@testable import WallpaperCore

final class HeadPoseTests: XCTestCase {
    let cal = Calibration.default

    func testCenteredFaceMapsToXYZero() {
        let p = headPose(faceCenterX: 0.5, faceCenterY: 0.5, faceWidth: 0.25, calibration: cal)
        XCTAssertEqual(p.x, 0, accuracy: 1e-9)
        XCTAssertEqual(p.y, 0, accuracy: 1e-9)
    }

    func testWiderFaceMeansCloser() {
        let near = headPose(faceCenterX: 0.5, faceCenterY: 0.5, faceWidth: 0.3, calibration: cal)
        let far = headPose(faceCenterX: 0.5, faceCenterY: 0.5, faceWidth: 0.2, calibration: cal)
        XCTAssertLessThan(near.z, far.z)
    }

    func testRightSideFaceGivesPositiveX() {
        let p = headPose(faceCenterX: 0.8, faceCenterY: 0.5, faceWidth: 0.25, calibration: cal)
        XCTAssertGreaterThan(p.x, 0)
    }

    func testTinyFaceStaysFinite() {
        let p = headPose(faceCenterX: 0.5, faceCenterY: 0.5, faceWidth: 0, calibration: cal)
        XCTAssertTrue(p.z.isFinite)
        XCTAssertLessThanOrEqual(p.z, cal.viewingDistanceCM * 2)
    }

    func testIdlePoseStaysInBounds() {
        var t = 0.0
        while t < 100 {
            let p = idlePose(at: t, calibration: cal)
            XCTAssertLessThanOrEqual(abs(p.x), 6.01)
            XCTAssertLessThanOrEqual(abs(p.y), 3.01)
            XCTAssertEqual(p.z, cal.viewingDistanceCM)
            t += 0.5
        }
    }

    func testLerpMidpoint() {
        let a = HeadPose(x: 0, y: 0, z: 40), b = HeadPose(x: 10, y: 4, z: 80)
        XCTAssertEqual(a.lerp(to: b, t: 0.5), HeadPose(x: 5, y: 2, z: 60))
    }
}
