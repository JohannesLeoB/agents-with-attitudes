import Design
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
                    .typeStyle(Tokens.TextStyle.bodyEmphasis, line: Tokens.TextStyle.bodyEmphasis.lineHeight)
                    .foregroundStyle(appearance.color(\.ink))
                    .frame(maxWidth: CGFloat(Tokens.Size.cardStateTextMaxWidth))
            }
            text
                .typeStyle(Tokens.TextStyle.body, line: Tokens.TextStyle.body.lineHeight)
                .foregroundStyle(appearance.color(\.inkTertiary))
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

extension ContentPlaceholder where Glyph == EmptyView, Action == EmptyView {
    public init(kind: Kind, title: Text? = nil, text: Text) {
        self.init(kind: kind, title: title, text: text, glyph: { EmptyView() }, action: { EmptyView() })
    }
}

extension ContentPlaceholder where Action == EmptyView {
    public init(kind: Kind, title: Text? = nil, text: Text, @ViewBuilder glyph: () -> Glyph) {
        self.init(kind: kind, title: title, text: text, glyph: glyph, action: { EmptyView() })
    }
}

extension ContentPlaceholder where Glyph == EmptyView {
    public init(kind: Kind, title: Text? = nil, text: Text, @ViewBuilder action: () -> Action) {
        self.init(kind: kind, title: title, text: text, glyph: { EmptyView() }, action: action)
    }
}
