import Foundation

public enum Theme: String, Codable, CaseIterable {
    case studio, glass, midnight, sunset
    public var title: String {
        switch self {
        case .studio: return "Studio (soft grey)"
        case .glass: return "Glass (frosted blue)"
        case .midnight: return "Midnight (neon)"
        case .sunset: return "Sunset (warm)"
        }
    }
}

public enum ClockStyle: String, Codable, CaseIterable {
    case digital, analog, glassPill, minimal, flip, neon
    public var title: String {
        switch self {
        case .digital: return "Digital 3D"
        case .analog: return "Analog"
        case .glassPill: return "Glass panel"
        case .minimal: return "Minimal + date"
        case .flip: return "Flip cards"
        case .neon: return "Neon glow"
        }
    }
}

public enum HeroKind: String, Codable, CaseIterable {
    case raceCar, retroCar, pickup, mouse
    public var title: String {
        switch self {
        case .raceCar: return "Race car"
        case .retroCar: return "Retro car"
        case .pickup: return "Pickup (edges by itself)"
        case .mouse: return "Mouse"
        }
    }
}

public enum FontDesign: String, Codable, CaseIterable {
    case sfPro, rounded, serif, mono
    public var title: String {
        switch self {
        case .sfPro: return "SF Pro"
        case .rounded: return "SF Rounded"
        case .serif: return "New York (serif)"
        case .mono: return "SF Mono"
        }
    }
}

public struct RGB: Codable, Equatable {
    public var r: Double, g: Double, b: Double
    public init(r: Double, g: Double, b: Double) { self.r = r; self.g = g; self.b = b }
}

/// Scales a color's brightness. Up to 1.0 it darkens; above 1.0 the color stays and glows (emission).
public func adjustedColor(_ c: RGB, brightness: Double) -> (color: RGB, emission: Double) {
    let b = max(0, brightness)
    if b <= 1 { return (RGB(r: c.r * b, g: c.g * b, b: c.b * b), 0) }
    return (c, b - 1)
}

public struct Appearance: Codable, Equatable {
    public static let defaultHeadline = "Parallax"
    public var theme: Theme
    public var clock: ClockStyle
    public var hero: HeroKind
    public var font: FontDesign
    public var headline: String
    /// nil = use the theme's own letter color.
    public var letterColor: RGB?
    public var brightness: Double

    public init(theme: Theme = .studio, clock: ClockStyle = .digital, hero: HeroKind = .raceCar,
                font: FontDesign = .rounded, headline: String = Appearance.defaultHeadline,
                letterColor: RGB? = nil, brightness: Double = 1.0) {
        self.theme = theme
        self.clock = clock
        self.hero = hero
        self.font = font
        self.headline = Appearance.sanitizedHeadline(headline)
        self.letterColor = letterColor
        self.brightness = min(2.0, max(0.2, brightness))
    }

    public static func sanitizedHeadline(_ s: String) -> String {
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? defaultHeadline : String(t.prefix(20))
    }

    private enum CodingKeys: String, CodingKey {
        case theme, clock, hero, font, headline, letterColor, brightness
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(theme: (try? c.decodeIfPresent(Theme.self, forKey: .theme)) ?? .studio,
                  clock: (try? c.decodeIfPresent(ClockStyle.self, forKey: .clock)) ?? .digital,
                  hero: (try? c.decodeIfPresent(HeroKind.self, forKey: .hero)) ?? .raceCar,
                  font: (try? c.decodeIfPresent(FontDesign.self, forKey: .font)) ?? .rounded,
                  headline: (try? c.decodeIfPresent(String.self, forKey: .headline)) ?? Appearance.defaultHeadline,
                  letterColor: try? c.decodeIfPresent(RGB.self, forKey: .letterColor),
                  brightness: (try? c.decodeIfPresent(Double.self, forKey: .brightness)) ?? 1.0)
    }

    private static let key = "appearance"

    public static func load(from defaults: UserDefaults = .standard) -> Appearance {
        guard let data = defaults.data(forKey: key),
              let a = try? JSONDecoder().decode(Appearance.self, from: data) else { return Appearance() }
        return a
    }

    public func save(to defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(self) { defaults.set(data, forKey: Appearance.key) }
    }
}
