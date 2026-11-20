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

public struct ToastView: View {
    @Environment(\.appearance) private var appearance
    let message: Text
    let undoLabel: Text?
    let onUndo: (() -> Void)?
    let failed: Bool
    let lasts: Double?
    let onDismiss: () -> Void

    public init(message: Text, undoLabel: Text? = nil, onUndo: (() -> Void)? = nil, failed: Bool = false, lasts: Double? = nil,
                onDismiss: @escaping () -> Void) {
        self.message = message
        self.undoLabel = undoLabel
        self.onUndo = onUndo
        self.failed = failed
        self.lasts = lasts
        self.onDismiss = onDismiss
    }

    private var stay: Double {
        if failed { return Tokens.Duration.toastFail }
        if let lasts, onUndo != nil { return lasts }
        return onUndo == nil ? Tokens.Duration.toast : Tokens.Duration.toastUndo
    }

    public var body: some View {
        HStack(spacing: CGFloat(Tokens.Spacing.step12)) {
            if failed {
                Glyph(.alert)
                    .padding(.leading, -CGFloat(Tokens.Spacing.step4))
            }
            message.lineLimit(1).help(message)
            if let undoLabel, let onUndo {
                Button(action: onUndo) {
                    undoLabel
                        .lineLimit(1)
                        .fixedSize()
                        .typeStyle(Tokens.TextStyle.control)
                        .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
                        .frame(height: CGFloat(Tokens.Size.controlHeightSmall))
                        .ring(Capsule(), appearance.color(\.onInverse))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .padding(.trailing, -CGFloat(Tokens.Spacing.step8))
            }
        }
        .font(.face(Tokens.TextSize.small))
        .foregroundStyle(appearance.color(\.onInverse))
        .padding(.horizontal, CGFloat(Tokens.Spacing.step12))
        .frame(height: CGFloat(Tokens.Size.controlHeight))
        .background(Capsule().fill(appearance.color(\.inverse)))
        .shadowLayers(Capsule())
        .task(id: stay) {
            try? await Task.sleep(for: .seconds(stay))
            if !Task.isCancelled { onDismiss() }
        }
    }
}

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

public struct BlockNotice<Actions: View>: View {
    let kind: NoticeKind
    let title: Text
    let text: Text?
    let inverted: Bool
    let actions: Actions

    public init(kind: NoticeKind, title: Text, text: Text? = nil, inverted: Bool = false, @ViewBuilder actions: () -> Actions) {
        self.kind = kind
        self.title = title
        self.text = text
        self.inverted = inverted
        self.actions = actions()
    }

    public var body: some View {
        Notice(kind: kind, title: title, text: text, inverted: inverted) {
            Glyph(kind == .success ? .check : .alert)
        } actions: {
            actions
        }
        .padding(.horizontal, Raster.listInset)
        .padding(.vertical, CGFloat(Tokens.Spacing.step4))
    }
}

extension BlockNotice where Actions == EmptyView {
    public init(kind: NoticeKind, title: Text, text: Text? = nil, inverted: Bool = false) {
        self.init(kind: kind, title: title, text: text, inverted: inverted) { EmptyView() }
    }
}
