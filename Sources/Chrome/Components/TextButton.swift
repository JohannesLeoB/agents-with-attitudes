import AppKit
import Design
import Shell
import SwiftUI

public enum TextButtonKind {
    case accent
    case neutral
    case signal
    case plain
    case quiet
    case sheet
    case inverse
}

public enum TextButtonSize {
    case regular
    case compact
}

public struct TextButton<Glyph: View>: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.isEnabled) private var isEnabled
    let label: Text
    let kind: TextButtonKind
    let size: TextButtonSize
    let disabled: Bool
    let pressed: Bool
    let truncates: Bool
    let plate: KeyPath<Colors, ColorValue>?
    let action: () -> Void
    let glyph: Glyph
    @State private var hovering = false

    private var off: Bool { disabled || !isEnabled }

    public init(label: Text, kind: TextButtonKind = .neutral, size: TextButtonSize = .regular, disabled: Bool = false,
                pressed: Bool = true, truncates: Bool = false, plate: KeyPath<Colors, ColorValue>? = nil,
                action: @escaping () -> Void, @ViewBuilder glyph: () -> Glyph) {
        self.label = label
        self.kind = kind
        self.size = size
        self.disabled = disabled
        self.pressed = pressed
        self.truncates = truncates
        self.plate = plate
        self.action = action
        self.glyph = glyph()
    }

    private var fill: Color {
        if let plate { return appearance.color(plate) }
        switch kind {
        case .accent: return appearance.color(\.inverse)
        case .sheet: return appearance.color(\.sheet)
        case .inverse: return appearance.color(hovering && !off ? \.inverseHot : \.inverseField)
        case .neutral, .signal, .plain, .quiet: return hovering && !off ? appearance.color(\.hover) : Color.clear
        }
    }

    private var foreground: Color {
        switch kind {
        case .accent: appearance.color(\.onInverse)
        case .neutral: appearance.color(\.ink)
        case .signal: appearance.color(\.signal)
        case .plain, .quiet: appearance.color(\.inkSecondary)
        case .sheet: appearance.color(\.sheetInk)
        case .inverse: appearance.color(\.onInverse)
        }
    }

    private var ringColor: Color? {
        switch kind {
        case .accent, .plain, .inverse: nil
        case .neutral, .quiet: appearance.color(\.lineStrong)
        case .signal: appearance.color(\.signal)
        case .sheet: appearance.color(\.sheetLineStrong)
        }
    }

    private var style: TypeStyle {
        kind == .inverse ? Tokens.TextStyle.body : Tokens.TextStyle.control
    }

    private var scale: Double {
        off || !pressed || kind == .inverse ? 1 : Tokens.Scale.pressButton
    }

    private var height: CGFloat {
        CGFloat(size == .regular ? Tokens.Size.controlHeight : Tokens.Size.chipHeight)
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                glyph
                label.lineLimit(1).truncationMode(.tail)
            }
            .fixedSize(horizontal: !truncates, vertical: false)
            .typeStyle(style)
            .foregroundStyle(foreground)
            .padding(.leading, CGFloat(Glyph.self == EmptyView.self ? Tokens.Spacing.step12 : Tokens.Spacing.step8))
            .padding(.trailing, CGFloat(Tokens.Spacing.step12))
            .frame(height: height)
            .background(Capsule().fill(fill))
            .ring(Capsule(), ringColor)
            .contentShape(Capsule())
            .opacity(off ? Tokens.Opacity.disabled : 1)
        }
        .buttonStyle(PressScaleButtonStyle(scale: scale))
        .disabled(disabled)
        .onHover { hovering = $0 }
        .animation(appearance.ease(Tokens.Duration.hover), value: hovering)
    }
}

extension TextButton where Glyph == EmptyView {
    public init(label: Text, kind: TextButtonKind = .neutral, size: TextButtonSize = .regular, disabled: Bool = false, pressed: Bool = true,
                truncates: Bool = false, plate: KeyPath<Colors, ColorValue>? = nil, action: @escaping () -> Void) {
        self.init(label: label, kind: kind, size: size, disabled: disabled, pressed: pressed, truncates: truncates, plate: plate,
                  action: action) { EmptyView() }
    }
}
