import Foundation

public struct Calibration: Codable, Equatable {
    public var screenIndex: Int
    public var viewingDistanceCM: Double
    /// Multiplier on head movement so small movements give a big effect.
    public var motionGain: Double

    public init(screenIndex: Int = 0, viewingDistanceCM: Double = 60, motionGain: Double = 2.5) {
        self.screenIndex = screenIndex
        self.viewingDistanceCM = viewingDistanceCM
        self.motionGain = motionGain
    }

    public static let `default` = Calibration()
    private static let key = "calibration"

    public static func load(from defaults: UserDefaults = .standard) -> Calibration {
        guard let data = defaults.data(forKey: key),
              var c = try? JSONDecoder().decode(Calibration.self, from: data) else {
            return .default
        }
        c.viewingDistanceCM = min(150, max(25, c.viewingDistanceCM))
        c.screenIndex = max(0, c.screenIndex)
        c.motionGain = min(6, max(1, c.motionGain))
        return c
    }

    public func save(to defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(self) {
            defaults.set(data, forKey: Calibration.key)
        }
    }
}
