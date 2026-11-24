import Design
import SwiftUI

public enum NoticeKind {
    case failure
    case success
    case warning
}

public enum NoticePlacement {
    case free
    case lane
    case sheet
    /// A notice among the blocks of a lane or card: on the list inset with a little air above and below.
    case block
}

public struct Notice<Glyph: View, Actions: View>: View {
    @Environment(\.appearance) private var appearance
    let kind: NoticeKind
    let title: Text
    let text: Text?
    let onSheet: Bool
    let inverted: Bool
    let placement: NoticePlacement
    let glyph: Glyph
    let actions: Actions

    public init(kind: NoticeKind, title: Text, text: Text?, onSheet: Bool = false, inverted: Bool = false, placement: NoticePlacement = .free,
                @ViewBuilder glyph: () -> Glyph, @ViewBuilder actions: () -> Actions) {
        self.kind = kind
        self.title = title
        self.text = text
        self.onSheet = onSheet
        self.inverted = inverted
        self.placement = placement
        self.glyph = glyph()
        self.actions = actions()
    }

    private var symbolTone: KeyPath<Colors, ColorValue> {
        if onSheet { return \.sheetInkSecondary }
        let ink = InkSet.of(inverted)
        switch kind {
        case .failure: return \.signal
        case .success: return ink.primary
        case .warning: return ink.secondary
        }
    }

    private var titleTone: KeyPath<Colors, ColorValue> { onSheet ? \.sheetInk : InkSet.of(inverted).primary }

    private var textTone: KeyPath<Colors, ColorValue> { onSheet ? \.sheetInkTertiary : InkSet.of(inverted).tertiary }

    private var ground: KeyPath<Colors, ColorValue> {
        if onSheet { return \.sheetWell }
        return inverted ? \.inverseField : \.well
    }

    public var body: some View {
        let symbol = Raster.mark
        HStack(alignment: .top, spacing: Raster.markGap) {
            glyph
                .foregroundStyle(appearance.color(symbolTone))
                .frame(width: symbol, height: symbol)
                .ring(Circle(), appearance.color(onSheet ? \.sheetLineStrong : symbolTone))
            VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step2)) {
                title
                    .typeStyle(Tokens.TextStyle.bodyEmphasis, line: Double(Raster.line))
                    .foregroundStyle(appearance.color(titleTone))
                if let text {
                    text
                        .typeStyle(Tokens.TextStyle.body, line: Double(Raster.line))
                        .foregroundStyle(appearance.color(textTone))
                }
                HStack(spacing: CGFloat(Tokens.Spacing.step8)) { actions }
                    .padding(.top, CGFloat(Tokens.Spacing.step8))
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, CGFloat(Tokens.Spacing.step4))
        }
        .padding(CGFloat(Tokens.Spacing.step8))
        .background(
            RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.notice))
                .fill(appearance.color(ground))
        )
        .padding(.horizontal, placement == .lane || placement == .block ? Raster.listInset : 0)
        .padding(.top, top)
        .padding(.bottom, placement == .block ? CGFloat(Tokens.Spacing.step4) : 0)
    }

    private var top: CGFloat {
        switch placement {
        case .free: 0
        case .lane: CGFloat(Tokens.Spacing.step8)
        case .sheet: CGFloat(Tokens.Spacing.step16)
        case .block: CGFloat(Tokens.Spacing.step4)
        }
    }
}

extension Notice where Glyph == Chrome.Glyph {
    /// A notice with the glyph its kind calls for, placed among the blocks of a lane or card unless told otherwise.
    public init(kind: NoticeKind, title: Text, text: Text? = nil, inverted: Bool = false, placement: NoticePlacement = .block,
                @ViewBuilder actions: () -> Actions) {
        self.init(kind: kind, title: title, text: text, inverted: inverted, placement: placement,
                  glyph: { Chrome.Glyph(kind == .success ? .check : .alert) }, actions: actions)
    }
}

extension Notice where Glyph == Chrome.Glyph, Actions == EmptyView {
    public init(kind: NoticeKind, title: Text, text: Text? = nil, inverted: Bool = false, placement: NoticePlacement = .block) {
        self.init(kind: kind, title: title, text: text, inverted: inverted, placement: placement) { EmptyView() }
    }
}
