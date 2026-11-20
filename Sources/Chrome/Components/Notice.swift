import Design
import Shell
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
        let symbol = CGFloat(Tokens.Size.symbolSize)
        HStack(alignment: .top, spacing: CGFloat(Tokens.Spacing.step20)) {
            glyph
                .foregroundStyle(appearance.color(symbolTone))
                .frame(width: symbol, height: symbol)
                .ring(Circle(), appearance.color(onSheet ? \.sheetLineStrong : symbolTone))
            VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step2)) {
                title
                    .font(.face(Tokens.TextSize.body, weight: Tokens.Weight.medium))
                    .foregroundStyle(appearance.color(titleTone))
                    .lineHeight(Tokens.Size.textLine, size: Tokens.TextSize.body)
                if let text {
                    text
                        .font(.face(Tokens.TextSize.body))
                        .foregroundStyle(appearance.color(textTone))
                        .lineHeight(Tokens.Size.textLine, size: Tokens.TextSize.body)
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
        .padding(.horizontal, placement == .lane ? CGFloat(Tokens.Spacing.step8) : 0)
        .padding(.top, top)
    }

    private var top: CGFloat {
        switch placement {
        case .free: 0
        case .lane: CGFloat(Tokens.Spacing.step8)
        case .sheet: CGFloat(Tokens.Spacing.step16)
        }
    }
}
