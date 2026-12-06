import Foundation

public struct Calibration: Codable, Equatable {
    public var screenIndex: Int
    public var viewingDistanceCM: Double

    public init(screenIndex: Int = 0, viewingDistanceCM: Double = 60) {
        self.screenIndex = screenIndex
        self.viewingDistanceCM = viewingDistanceCM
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
        return c
    }

    public func save(to defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(self) {
            defaults.set(data, forKey: Calibration.key)
        }
    }
}
