import Design
import Shell
import SwiftUI

public struct ContentPlaceholder<Glyph: View, Action: View>: View {
    public enum Kind {
        case loading
        case permissionRequired
        case failed
        case noResults
        case empty
    }

    @Environment(\.appearance) private var appearance
    let kind: Kind
    let title: Text?
    let text: Text
    let glyph: Glyph
    let action: Action

    public init(kind: Kind, title: Text? = nil, text: Text, @ViewBuilder glyph: () -> Glyph, @ViewBuilder action: () -> Action) {
        self.kind = kind
        self.title = title
        self.text = text
        self.glyph = glyph()
        self.action = action()
    }

    public var body: some View {
        let symbol = CGFloat(Tokens.Size.symbolSize)
        VStack(spacing: CGFloat(Tokens.Spacing.step12)) {
            ZStack {
                if kind == .loading { Spinner() } else { glyph }
            }
            .foregroundStyle(appearance.color(\.inkTertiary))
            .frame(width: symbol, height: symbol)
            .ring(Circle(), appearance.color(\.lineStrong))
            if let title {
                title
                    .typeStyle(Tokens.TextStyle.bodyEmphasis)
                    .foregroundStyle(appearance.color(\.ink))
                    .lineHeight(Tokens.TextStyle.bodyEmphasis.lineHeight, size: Tokens.TextStyle.bodyEmphasis.size)
                    .frame(maxWidth: CGFloat(Tokens.Size.cardStateTextMaxWidth))
            }
            text
                .typeStyle(Tokens.TextStyle.body)
                .foregroundStyle(appearance.color(\.inkTertiary))
                .lineHeight(Tokens.TextStyle.body.lineHeight, size: Tokens.TextStyle.body.size)
                .frame(maxWidth: CGFloat(Tokens.Size.cardStateTextMaxWidth))
            action
        }
        .multilineTextAlignment(.center)
        .padding(CGFloat(Tokens.Spacing.step24))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

extension ContentPlaceholder where Glyph == EmptyView, Action == EmptyView {
    public init(loading text: Text) {
        self.init(kind: .loading, text: text, glyph: { EmptyView() }, action: { EmptyView() })
    }
}
