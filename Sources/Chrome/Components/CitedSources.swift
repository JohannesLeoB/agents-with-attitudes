import Design
import Shell
import SwiftUI

public struct CitedSources: View {
    public struct Source: Identifiable, Equatable {
        public let number: Int
        public let title: String
        public let short: String
        public let detail: String

        public init(number: Int, title: String, short: String, detail: String) {
            self.number = number
            self.title = title
            self.short = short
            self.detail = detail
        }

        public var id: Int { number }
    }

    @Environment(\.appearance) private var appearance
    let sources: [Source]
    let title: String
    let showHelp: String
    let hideHelp: String
    let ink: InkSet
    let field: KeyPath<Colors, ColorValue>
    let hot: KeyPath<Colors, ColorValue>
    @Binding var open: Bool
    @Binding var lit: Int?
    let pick: (Int) -> Void

    public init(sources: [Source], title: String, showHelp: String, hideHelp: String, ink: InkSet = .lane,
                field: KeyPath<Colors, ColorValue> = \.well, hot: KeyPath<Colors, ColorValue> = \.hover,
                open: Binding<Bool>, lit: Binding<Int?>, pick: @escaping (Int) -> Void) {
        self.sources = sources
        self.title = title
        self.showHelp = showHelp
        self.hideHelp = hideHelp
        self.ink = ink
        self.field = field
        self.hot = hot
        _open = open
        _lit = lit
        self.pick = pick
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step6)) {
            Disclosure(open: open, help: open ? hideHelp : showHelp) {
                HStack(spacing: CGFloat(Tokens.Spacing.step6)) {
                    Glyph.small(.link)
                    Text(verbatim: title)
                }
                .font(.face(Tokens.TextSize.small))
                .foregroundStyle(appearance.color(ink.tertiary))
            } action: {
                open.toggle()
            }
            ChipWrapLayout(gap: CGFloat(Tokens.Spacing.step4)) {
                ForEach(sources) { source in
                    chip(source)
                }
            }
            if open {
                VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step2)) {
                    ForEach(sources) { source in
                        line(source)
                    }
                }
                .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(appearance.ease(Tokens.Duration.chevron), value: open)
        .animation(appearance.ease(Tokens.Duration.hover), value: lit)
    }

    private func mark(_ number: Int, side: Double, filled: Bool) -> some View {
        Text(verbatim: String(number))
            .font(.face(Tokens.TextSize.small, weight: Tokens.Weight.medium))
            .monospacedDigit()
            .foregroundStyle(appearance.color(ink.secondary))
            .frame(width: CGFloat(side), height: CGFloat(side))
            .background(Circle().fill(filled ? appearance.color(field) : Color.clear))
            .ring(Circle(), filled ? nil : appearance.color(ink.line))
    }

    private func chip(_ source: Source) -> some View {
        let shining = lit == source.number
        return Button { pick(source.number) } label: {
            HStack(spacing: CGFloat(Tokens.Spacing.step6)) {
                mark(source.number, side: Tokens.Spacing.step16, filled: true)
                Text(verbatim: source.short)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .font(.face(Tokens.TextSize.small))
            .foregroundStyle(appearance.color(shining ? ink.primary : ink.secondary))
            .padding(.leading, CGFloat(Tokens.Spacing.step4))
            .padding(.trailing, CGFloat(Tokens.Spacing.step10))
            .frame(height: CGFloat(Tokens.Size.chipHeight))
            .background(Capsule().fill(shining ? appearance.color(hot) : Color.clear))
            .ring(Pill(), appearance.color(ink.line))
            .contentShape(Capsule())
        }
        .buttonStyle(PressScaleButtonStyle(scale: Tokens.Scale.pressButton))
        .help(Text(verbatim: source.detail))
        .onHover { lit = $0 ? source.number : (lit == source.number ? nil : lit) }
    }

    private func line(_ source: Source) -> some View {
        let shining = lit == source.number
        return Button { pick(source.number) } label: {
            HStack(alignment: .top, spacing: CGFloat(Tokens.Spacing.step10)) {
                mark(source.number, side: Tokens.Size.sourceMark, filled: false)
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: source.title)
                        .font(.face(Tokens.TextSize.body, weight: Tokens.Weight.medium))
                        .foregroundStyle(appearance.color(ink.primary))
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Text(verbatim: source.detail)
                        .font(.face(Tokens.TextSize.small))
                        .foregroundStyle(appearance.color(ink.tertiary))
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, CGFloat(Tokens.Spacing.step6))
            .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
            .background(RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row)).fill(shining ? appearance.color(hot) : Color.clear))
            .contentShape(RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row)))
        }
        .buttonStyle(PressScaleButtonStyle(scale: Tokens.Scale.pressRow))
        .padding(.leading, -CGFloat(Tokens.Spacing.step8))
        .help(Text(verbatim: source.detail))
        .onHover { lit = $0 ? source.number : (lit == source.number ? nil : lit) }
    }
}
