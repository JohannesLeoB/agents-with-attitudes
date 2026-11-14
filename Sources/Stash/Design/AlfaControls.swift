import Chrome
import Design
import Shell
import SwiftUI

struct AlfaButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary, quiet, danger }
    var kind: Kind = .secondary

    @Environment(\.isEnabled) private var isEnabled
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.alfaSmallMedium)
            .lineLimit(1)
            .padding(.horizontal, Tok.Space.step12)
            .frame(minHeight: 28)
            .foregroundStyle(foreground)
            .background(background(pressed: configuration.isPressed), in: RoundedRectangle(cornerRadius: Tok.Radius.notice, style: .continuous))
            .overlay {
                if kind == .secondary {
                    RoundedRectangle(cornerRadius: Tok.Radius.notice, style: .continuous)
                        .strokeBorder(Tok.C.line, lineWidth: Tok.Size.hairline)
                }
            }
            .opacity(isEnabled ? 1 : 0.4)
            .onHover { hovering = $0 }
            .animation(.alfaHover, value: hovering)
    }

    private var foreground: Color {
        switch kind {
        case .primary: Tok.C.onInv
        case .secondary: Tok.C.ink
        case .quiet: Tok.C.ink2
        case .danger: Tok.C.signal
        }
    }

    private func background(pressed: Bool) -> Color {
        switch kind {
        case .primary: pressed ? Tok.C.invHot.opacity(2) : Tok.C.inv
        case .secondary: pressed || hovering ? Tok.C.line : Tok.C.well
        case .quiet, .danger: pressed || hovering ? Tok.C.hover : Color.clear
        }
    }
}

extension ButtonStyle where Self == AlfaButtonStyle {
    static var alfa: AlfaButtonStyle { AlfaButtonStyle() }
    static func alfa(_ kind: AlfaButtonStyle.Kind) -> AlfaButtonStyle { AlfaButtonStyle(kind: kind) }
}

struct AlfaIconButton: View {
    let symbol: String
    var help: String = ""
    var tint: Color = Tok.C.ink2
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        if let path = StashGlyph.known(symbol) {
            SymbolButton(help: help.isEmpty ? symbol : help, glyph: .more, customPath: path,
                         tone: tint == Tok.C.signal ? \.signal : \.inkTertiary,
                         hoverTone: tint == Tok.C.signal ? \.signal : \.ink, ringed: false, hover: .fill, action: action)
        } else {
            Button(action: action) {
                Image(systemName: symbol)
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(tint)
                    .frame(width: 28, height: 28)
                    .background(hovering ? Tok.C.hover : Color.clear, in: RoundedRectangle(cornerRadius: Tok.Radius.capsule, style: .continuous))
            }
            .buttonStyle(.plain)
            .onHover { hovering = $0 }
            .help(help)
            .accessibilityLabel(help.isEmpty ? symbol : help)
        }
    }
}

struct AlfaSegmented<Option: Hashable>: View {
    let options: [Option]
    @Binding var selection: Option
    let title: (Option) -> String
    var symbol: ((Option) -> String)?
    var iconOnly = false
    @Namespace private var pill

    var body: some View {
        ViewThatFits(in: .horizontal) {
            strip(padding: 10)
            strip(padding: 5)
        }
        .padding(2)
        .background(Tok.C.well, in: RoundedRectangle(cornerRadius: Tok.Radius.capsule, style: .continuous))
    }

    private func strip(padding: CGFloat) -> some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.self) { option in
                let selected = option == selection
                Button {
                    withAnimation(.alfaHover) { selection = option }
                } label: {
                    HStack(spacing: 4) {
                        if let symbol { Image(systemName: symbol(option)).font(.system(size: 11)) }
                        if !(iconOnly && symbol != nil) {
                            Text(title(option)).lineLimit(1).fixedSize()
                        }
                    }
                    .font(selected ? .alfaSmallMedium : .alfaSmall)
                    .foregroundStyle(selected ? Tok.C.ink : Tok.C.ink3)
                    .padding(.horizontal, iconOnly && symbol != nil ? 8 : padding)
                    .frame(height: 24)
                    .background {
                        if selected {
                            RoundedRectangle(cornerRadius: Tok.Radius.capsule, style: .continuous)
                                .fill(Tok.C.lane)
                                .shadow(color: .black.opacity(0.12), radius: 1, y: 1)
                                .matchedGeometryEffect(id: "pill", in: pill)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(title(option))
                .accessibilityLabel(title(option))
            }
        }
    }
}

struct AlfaFieldModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .textFieldStyle(.plain)
            .font(.alfaBody)
            .foregroundStyle(Tok.C.ink)
            .padding(.horizontal, 8)
            .frame(minHeight: 28)
            .background(Tok.C.well, in: RoundedRectangle(cornerRadius: Tok.Radius.capsule, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Tok.Radius.capsule, style: .continuous)
                .strokeBorder(Tok.C.line, lineWidth: Tok.Size.hairline))
    }
}

extension View {
    func alfaField() -> some View { modifier(AlfaFieldModifier()) }
}

struct LaneHeader<Trailing: View>: View {
    let title: String
    var subtitle: String = ""
    var lane = LaneKind.center
    @ViewBuilder var trailing: Trailing

    var body: some View {
        LaneHead(lane: lane) {
            HeaderTitle(text: Text(verbatim: title))
            if !subtitle.isEmpty {
                Text(verbatim: subtitle)
                    .designText(\.inkTertiary, size: Tokens.TextSize.small)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            Spacer(minLength: CGFloat(Tokens.Spacing.step8))
            trailing
        }
        .overlay(alignment: .bottom) { Hairline() }
    }
}

struct ToastView: View {
    let text: String
    var undo: (() -> Void)?

    var body: some View {
        HStack(spacing: Tok.Space.step12) {
            Text(text).lineLimit(2).truncationMode(.middle).multilineTextAlignment(.leading)
            if let undo {
                Button("Rückgängig", action: undo).buttonStyle(.plain).underline().fixedSize()
            }
        }
            .font(.alfaSmallMedium)
            .foregroundStyle(Tok.C.onInv)
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .frame(minHeight: 28)
            .frame(maxWidth: 380)
            .background(Tok.C.inv, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .shadow(color: .black.opacity(0.2), radius: 8, y: 2)
            .transition(.opacity.combined(with: .move(edge: .bottom)))
    }
}
