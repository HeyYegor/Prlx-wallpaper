import XCTest
@testable import WallpaperCore

final class AppearanceTests: XCTestCase {
    private func freshDefaults() -> UserDefaults {
        let name = "test-\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return d
    }

    func testDefaults() {
        let a = Appearance()
        XCTAssertEqual(a.headline, "Parallax")
        XCTAssertEqual(a.brightness, 1.0)
        XCTAssertNil(a.letterColor)
    }

    func testRoundTrip() {
        let d = freshDefaults()
        let a = Appearance(theme: .glass, clock: .flip, hero: .mouse, font: .serif, headline: "Hello",
                           letterColor: RGB(r: 0.1, g: 0.2, b: 0.3), brightness: 1.5)
        a.save(to: d)
        XCTAssertEqual(Appearance.load(from: d), a)
    }

    func testHeadlineSanitized() {
        XCTAssertEqual(Appearance.sanitizedHeadline("   "), "Parallax")
        XCTAssertEqual(Appearance.sanitizedHeadline(" Hi "), "Hi")
        XCTAssertEqual(Appearance.sanitizedHeadline(String(repeating: "x", count: 50)).count, 20)
    }

    func testBrightnessClamped() {
        XCTAssertEqual(Appearance(brightness: 9).brightness, 2.0)
        XCTAssertEqual(Appearance(brightness: -1).brightness, 0.2)
    }

    func testMissingKeysFallBackToDefaults() throws {
        let a = try JSONDecoder().decode(Appearance.self, from: Data("{}".utf8))
        XCTAssertEqual(a, Appearance())
    }

    func testUnknownEnumValueFallsBack() throws {
        let a = try JSONDecoder().decode(Appearance.self, from: Data(#"{"theme":"nope","hero":"mouse"}"#.utf8))
        XCTAssertEqual(a.theme, .studio)
        XCTAssertEqual(a.hero, .mouse)
    }

    func testAdjustedColor() {
        let c = RGB(r: 0.8, g: 0.4, b: 0.2)
        XCTAssertEqual(adjustedColor(c, brightness: 1).color, c)
        XCTAssertEqual(adjustedColor(c, brightness: 0.5).color, RGB(r: 0.4, g: 0.2, b: 0.1))
        let bright = adjustedColor(c, brightness: 1.5)
        XCTAssertEqual(bright.color, c)
        XCTAssertEqual(bright.emission, 0.5, accuracy: 1e-9)
    }

    func testEnumsHaveEnoughOptions() {
        XCTAssertGreaterThanOrEqual(ClockStyle.allCases.count, 5)
        XCTAssertGreaterThanOrEqual(HeroKind.allCases.count, 4)
        XCTAssertGreaterThanOrEqual(Theme.allCases.count, 3)
    }
}
