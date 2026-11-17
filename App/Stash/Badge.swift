import Chrome
import Design
import Stash
import SwiftUI

struct Badge: View {
    @Environment(\.appearance) private var appearance
    enum Style { case quiet, inverse, signal }

    let text: String
    var style: Style = .quiet
    var symbol: String? = nil

    var body: some View {
        HStack(spacing: 4) {
            if let symbol { Image(systemName: symbol).font(.system(size: 10)) }
            Text(text).lineLimit(1)
        }
        .fixedSize()
        .font(.face(Tokens.TextSize.small, weight: Tokens.Weight.medium))
        .padding(.horizontal, Tokens.Spacing.step8)
        .frame(height: Tokens.Size.chipHeight)
        .foregroundStyle(foreground)
        .background(background, in: Capsule())
        .overlay { if style != .inverse { Capsule().strokeBorder(border, lineWidth: Tokens.Size.hairline) } }
    }

    private var foreground: Color {
        switch style {
        case .quiet: appearance.color(\.inkSecondary)
        case .inverse: appearance.color(\.onInverse)
        case .signal: appearance.color(\.signal)
        }
    }

    private var background: Color {
        switch style {
        case .quiet, .signal: appearance.color(\.well)
        case .inverse: appearance.color(\.inverse)
        }
    }

    private var border: Color { style == .signal ? appearance.color(\.signal).opacity(0.5) : appearance.color(\.line) }
}
