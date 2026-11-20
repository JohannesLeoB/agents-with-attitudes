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
        case .inverse: return appearance.color(hovering && !disabled ? \.inverseHot : \.inverseField)
        case .neutral, .signal, .plain, .quiet: return hovering && !disabled ? appearance.color(\.hover) : Color.clear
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
        disabled || !pressed || kind == .inverse ? 1 : Tokens.Scale.pressButton
    }

    private var height: CGFloat {
        CGFloat(size == .regular ? Tokens.Spacing.step28 : Tokens.Size.chipHeight)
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
            .opacity(disabled ? Tokens.Opacity.disabled : 1)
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

public enum SymbolHover {
    case ring
    case fill
    case tint
    case none
}

public struct SymbolButton: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.headTool) private var headTool
    let help: String
    let glyph: Icon
    let customPath: IconPath?
    let selected: Bool
    let disabled: Bool
    let dimmed: Bool?
    let side: Double
    let glyphSize: Double
    let tone: KeyPath<Colors, ColorValue>?
    let hoverTone: KeyPath<Colors, ColorValue>?
    let ringed: Bool
    let plate: KeyPath<Colors, ColorValue>?
    let ringTone: KeyPath<Colors, ColorValue>
    let hover: SymbolHover
    let hoverFill: KeyPath<Colors, ColorValue>
    let pressed: Bool
    let action: () -> Void
    @State private var hovering = false

    public init(help: String, glyph: Icon, customPath: IconPath? = nil, selected: Bool = false, disabled: Bool = false,
                dimmed: Bool? = nil, side: Double = Tokens.Size.symbolSize, glyphSize: Double = SheetValues.iconSize,
                tone: KeyPath<Colors, ColorValue>? = \.inkTertiary, hoverTone: KeyPath<Colors, ColorValue>? = \.ink,
                ringed: Bool = true, plate: KeyPath<Colors, ColorValue>? = nil, ringTone: KeyPath<Colors, ColorValue> = \.lineStrong,
                hover: SymbolHover = .ring, hoverFill: KeyPath<Colors, ColorValue> = \.hover, pressed: Bool = true,
                action: @escaping () -> Void) {
        self.help = help
        self.glyph = glyph
        self.customPath = customPath
        self.selected = selected
        self.disabled = disabled
        self.dimmed = dimmed
        self.side = side
        self.glyphSize = glyphSize
        self.tone = tone
        self.hoverTone = hoverTone
        self.ringed = ringed
        self.plate = plate
        self.ringTone = ringTone
        self.hover = hover
        self.hoverFill = hoverFill
        self.pressed = pressed
        self.action = action
    }

    private var live: Bool { hovering && !disabled }

    private var reaction: SymbolHover { headTool ? .none : hover }

    private var foreground: AnyShapeStyle {
        if selected { return AnyShapeStyle(appearance.color(\.onInverse)) }
        let key = live && reaction != .none ? hoverTone ?? tone : tone
        return key.map { AnyShapeStyle(appearance.color($0)) } ?? AnyShapeStyle(.foreground)
    }

    private var fill: Color {
        if selected { return appearance.color(\.inverse) }
        if live && reaction == .fill { return appearance.color(hoverFill) }
        return plate.map { appearance.color($0) } ?? Color.clear
    }

    private var ring: Color? {
        if selected { return nil }
        if live && reaction == .ring { return appearance.color(\.inkTertiary) }
        return ringed ? appearance.color(ringTone) : nil
    }

    public var body: some View {
        Button(action: action) {
            Group {
                if let customPath { Glyph(path: customPath, size: glyphSize) } else { Glyph(glyph, size: glyphSize) }
            }
                .frame(width: CGFloat(side), height: CGFloat(side))
                .foregroundStyle(foreground)
                .background(Circle().fill(fill))
                .ring(Circle(), ring)
                .contentShape(Circle())
                .opacity(dimmed ?? disabled ? Tokens.Opacity.disabled : 1)
        }
        .buttonStyle(PressScaleButtonStyle(scale: disabled || !pressed || headTool ? 1 : Tokens.Scale.pressButton))
        .disabled(disabled)
        .help(Text(verbatim: help))
        .accessibilityLabel(Text(verbatim: help))
        .onHover { hovering = $0 }
        .animation(appearance.ease(Tokens.Duration.hover), value: live)
        .animation(appearance.ease(Tokens.Duration.hover), value: plate)
    }
}

public struct Glyph: View {
    let path: IconPath
    let size: Double
    let stroke: Double

    public init(_ glyph: Icon, size: Double = SheetValues.iconSize, stroke: Double = SheetValues.iconStroke) {
        self.init(path: glyph.path, size: size, stroke: stroke)
    }

    public init(path: IconPath, size: Double = SheetValues.iconSize, stroke: Double = SheetValues.iconStroke) {
        self.path = path
        self.size = size
        self.stroke = stroke
    }

    public var body: some View {
        GlyphOutline(icon: path)
            .stroke(style: StrokeStyle(lineWidth: CGFloat(stroke * size / SheetValues.iconBox), lineCap: .round, lineJoin: .round))
            .frame(width: CGFloat(size), height: CGFloat(size))
    }
}

extension Glyph {
    public static func small(_ glyph: Icon) -> Glyph {
        Glyph(glyph, size: SheetValues.smallIcon, stroke: SheetValues.smallIconStroke)
    }

    public static func tiny(_ glyph: Icon) -> Glyph {
        Glyph(glyph, size: SheetValues.tinyIcon, stroke: SheetValues.tinyIconStroke)
    }
}

public struct GlyphOutline: Shape {
    let icon: IconPath

    public init(icon: IconPath) {
        self.icon = icon
    }

    public func path(in rect: CGRect) -> Path {
        let scale = rect.width / CGFloat(SheetValues.iconBox)
        func point(_ x: Double, _ y: Double) -> CGPoint {
            CGPoint(x: rect.minX + CGFloat(x) * scale, y: rect.minY + CGFloat(y) * scale)
        }
        var outline = Path()
        for segment in icon.segments {
            switch segment {
            case .move(let x, let y): outline.move(to: point(x, y))
            case .line(let x, let y): outline.addLine(to: point(x, y))
            case .cubic(let c1x, let c1y, let c2x, let c2y, let x, let y):
                outline.addCurve(to: point(x, y), control1: point(c1x, c1y), control2: point(c2x, c2y))
            case .close: outline.closeSubpath()
            }
        }
        return outline
    }
}

public struct PressScaleButtonStyle: ButtonStyle {
    let scale: Double

    public init(scale: Double) {
        self.scale = scale
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? CGFloat(scale) : 1)
    }
}

public struct ChoiceButton: View {
    @Environment(\.appearance) private var appearance
    let label: Text
    let truncation: Text.TruncationMode
    let entries: () -> [MenuEntry]
    let anchor: AnchorBox?
    @State private var own = AnchorBox()

    public init(label: Text, truncation: Text.TruncationMode = .tail, entries: @escaping () -> [MenuEntry], anchor: AnchorBox? = nil) {
        self.label = label
        self.truncation = truncation
        self.entries = entries
        self.anchor = anchor
    }

    public var body: some View {
        Button(action: open) {
            HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                label.lineLimit(1).truncationMode(truncation)
                Glyph(.chevron, size: Tokens.Spacing.step12, stroke: SheetValues.smallIconStroke)
            }
            .font(.face(Tokens.TextSize.body))
            .foregroundStyle(appearance.color(\.ink))
            .padding(.leading, CGFloat(Tokens.Spacing.step12))
            .padding(.trailing, CGFloat(Tokens.Spacing.step8))
            .frame(height: CGFloat(Tokens.Spacing.step28))
            .ring(Capsule(), appearance.color(\.lineStrong))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(label)
        .background(AnchorMarker(box: anchor ?? own))
    }

    private func open() {
        (anchor ?? own).showMenu(entries())
    }
}
