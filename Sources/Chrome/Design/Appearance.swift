import Core
import Design
import SwiftUI

public struct Appearance: Equatable, Sendable {
    public let dark: Bool
    public let still: Bool
    public let tempo: Double
    public let texts: Texts

    public init(dark: Bool, still: Bool, tempo: Double = 1, texts: Texts = Texts()) {
        self.dark = dark
        self.still = still
        self.tempo = tempo
        self.texts = texts
    }

    public static func tempo(_ gait: Gait) -> Double {
        switch gait {
        case .playful: 1
        case .sober: Tokens.Ratio.tempoBrisk
        }
    }

    public var colors: Colors { dark ? .dark : .light }

    public var shadows: Shadows { dark ? .dark : .light }

    public var moods: Moods { dark ? .dark : .light }

    public func paint(_ value: ColorValue) -> Color {
        Color(.sRGB, red: value.red, green: value.green, blue: value.blue, opacity: value.alpha)
    }

    public func color(_ key: KeyPath<Colors, ColorValue>) -> Color {
        paint(colors[keyPath: key])
    }

    public func mood(_ key: KeyPath<Moods, ColorValue>) -> Color {
        paint(moods[keyPath: key])
    }

    public func ease(_ seconds: Double, _ curve: CubicBezier = Tokens.Easing.standard, delay: Double = 0) -> Animation? {
        still ? nil : Animation.timingCurve(curve.x1, curve.y1, curve.x2, curve.y2, duration: seconds * tempo).delay(delay * tempo)
    }

    public func paced(_ motion: SpringMotion) -> SpringMotion {
        SpringMotion(response: motion.response * tempo, dampingFraction: motion.dampingFraction)
    }

    public func spring(_ motion: SpringMotion) -> Animation? {
        still ? nil : .spring(paced(motion))
    }

    public func motion(_ animation: Animation) -> Animation? {
        still ? nil : animation
    }

    public func ease(_ timing: Timing) -> Animation? {
        ease(timing.duration, timing.easing, delay: timing.delay)
    }

    public var locale: Locale { texts.locale }

    public func text(_ key: String) -> Text { texts.text(key) }

    public func string(_ key: String) -> String { texts.string(key) }

    public func format(_ key: String, _ arguments: String...) -> String { texts.format(key, arguments: arguments) }

    public func format(_ key: String, arguments: [String]) -> String { texts.format(key, arguments: arguments) }

    public func count(_ key: String, _ number: Int, _ arguments: String...) -> String { texts.count(key, number, arguments: arguments) }

    public func count(_ key: String, _ number: Int, arguments: [String]) -> String { texts.count(key, number, arguments: arguments) }
}

extension Appearance {
    public func stackStep(_ level: Int) -> StackStep {
        let steps = dark ? Tokens.stackDark : Tokens.stackLight
        return steps[max(0, min(level, steps.count - 1))]
    }
}

private struct AppearanceKey: EnvironmentKey {
    static let defaultValue = Appearance(dark: false, still: false)
}

private struct NarrowCardKey: EnvironmentKey {
    static let defaultValue = false
}

private struct PillRoomKey: EnvironmentKey {
    static let defaultValue: CGFloat? = nil
}

extension EnvironmentValues {
    public var appearance: Appearance {
        get { self[AppearanceKey.self] }
        set { self[AppearanceKey.self] = newValue }
    }

    public var narrowCard: Bool {
        get { self[NarrowCardKey.self] }
        set { self[NarrowCardKey.self] = newValue }
    }

    public var pillRoom: CGFloat? {
        get { self[PillRoomKey.self] }
        set { self[PillRoomKey.self] = newValue }
    }
}
