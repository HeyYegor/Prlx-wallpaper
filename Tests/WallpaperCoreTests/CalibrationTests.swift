import XCTest
@testable import WallpaperCore

final class CalibrationTests: XCTestCase {
    private func freshDefaults() -> UserDefaults {
        let name = "test-\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return d
    }

    func testDefaultsAre60cmScreenZero() {
        XCTAssertEqual(Calibration.default.viewingDistanceCM, 60)
        XCTAssertEqual(Calibration.default.screenIndex, 0)
    }

    func testDefaultGainIs2point5AndClamps() {
        XCTAssertEqual(Calibration.default.motionGain, 2.5)
        let d = freshDefaults()
        Calibration(screenIndex: 0, viewingDistanceCM: 60, motionGain: 99).save(to: d)
        XCTAssertEqual(Calibration.load(from: d).motionGain, 6)
        Calibration(screenIndex: 0, viewingDistanceCM: 60, motionGain: 0).save(to: d)
        XCTAssertEqual(Calibration.load(from: d).motionGain, 1)
    }

    func testRoundTripThroughUserDefaults() {
        let d = freshDefaults()
        let c = Calibration(screenIndex: 1, viewingDistanceCM: 80)
        c.save(to: d)
        XCTAssertEqual(Calibration.load(from: d), c)
    }

    func testLoadClampsDistance() {
        let d = freshDefaults()
        Calibration(screenIndex: 0, viewingDistanceCM: 5).save(to: d)
        XCTAssertEqual(Calibration.load(from: d).viewingDistanceCM, 25)
        Calibration(screenIndex: 0, viewingDistanceCM: 900).save(to: d)
        XCTAssertEqual(Calibration.load(from: d).viewingDistanceCM, 150)
    }
}
