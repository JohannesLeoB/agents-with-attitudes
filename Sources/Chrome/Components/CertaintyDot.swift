import Design
import SwiftUI

public struct CertaintyDot: View {
    public enum Level: Sendable {
        case sure
        case likely
        case guess
    }

    @Environment(\.appearance) private var appearance
    let level: Level
    let label: Text

    public init(level: Level, label: Text) {
        self.level = level
        self.label = label
    }

    private var fill: KeyPath<Colors, ColorValue>? {
        switch level {
        case .sure: \.ink
        case .likely: \.inkTertiary
        case .guess: nil
        }
    }

    public var body: some View {
        let side = CGFloat(Tokens.Spacing.statusDot)
        ZStack {
            if let fill { Circle().fill(appearance.color(fill)) }
        }
        .frame(width: side, height: side)
        .overlay {
            Circle().strokeBorder(appearance.color(level == .sure ? \.ink : \.inkTertiary), lineWidth: CGFloat(Tokens.Size.hairline))
        }
        .help(label)
        .accessibilityElement()
        .accessibilityLabel(label)
    }
}
