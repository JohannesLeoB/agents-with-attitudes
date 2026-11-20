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
    let help: String
    let glyph: Icon
    let customPath: IconPath?
    let look: SymbolLook
    let glyphSize: Double
    let action: () -> Void

    public init(help: String, glyph: Icon, customPath: IconPath? = nil, selected: Bool = false, disabled: Bool = false,
                dimmed: Bool? = nil, side: Double = Tokens.Size.symbolSize, glyphSize: Double = Tokens.Size.icon,
                tone: KeyPath<Colors, ColorValue>? = \.inkTertiary, hoverTone: KeyPath<Colors, ColorValue>? = \.ink,
                ringed: Bool = true, plate: KeyPath<Colors, ColorValue>? = nil, ringTone: KeyPath<Colors, ColorValue> = \.lineStrong,
                hover: SymbolHover = .ring, hoverFill: KeyPath<Colors, ColorValue> = \.hover, pressed: Bool = true,
                action: @escaping () -> Void) {
        self.help = help
        self.glyph = glyph
        self.customPath = customPath
        self.glyphSize = glyphSize
        look = SymbolLook(selected: selected, disabled: disabled, dimmed: dimmed, side: side, tone: tone, hoverTone: hoverTone, ringed: ringed,
                          plate: plate, ringTone: ringTone, hover: hover, hoverFill: hoverFill, pressed: pressed)
        self.action = action
    }

    public var body: some View {
        SymbolFace(help: help, look: look, action: action) {
            if let customPath { Glyph(path: customPath, size: glyphSize) } else { Glyph(glyph, size: glyphSize) }
        }
    }
}

struct SymbolLook {
    var selected = false
    var disabled = false
    var dimmed: Bool?
    var side = Tokens.Size.symbolSize
    var tone: KeyPath<Colors, ColorValue>? = \.inkTertiary
    var hoverTone: KeyPath<Colors, ColorValue>? = \.ink
    var ink: Color?
    var rest = 1.0
    var ringed = true
    var plate: KeyPath<Colors, ColorValue>?
    var ringTone: KeyPath<Colors, ColorValue> = \.lineStrong
    var hover = SymbolHover.ring
    var hoverFill: KeyPath<Colors, ColorValue> = \.hover
    var pressed = true
    var alert = false
}

struct SymbolFace<Face: View>: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.headTool) private var headTool
    let help: String
    let look: SymbolLook
    let action: () -> Void
    @ViewBuilder let face: Face
    @State private var hovering = false

    private var live: Bool { hovering && !look.disabled }

    private var reaction: SymbolHover { headTool ? .none : look.hover }

    private var foreground: AnyShapeStyle {
        if look.selected { return AnyShapeStyle(appearance.color(\.onInverse)) }
        if let ink = look.ink { return AnyShapeStyle(ink) }
        let key = live && reaction != .none ? look.hoverTone ?? look.tone : look.tone
        return key.map { AnyShapeStyle(appearance.color($0)) } ?? AnyShapeStyle(.foreground)
    }

    private var fill: Color {
        if look.selected { return appearance.color(\.inverse) }
        if live && reaction == .fill { return appearance.color(look.hoverFill) }
        return look.plate.map { appearance.color($0) } ?? Color.clear
    }

    private var ring: Color? {
        if look.selected { return nil }
        if live && reaction == .ring { return appearance.color(\.inkTertiary) }
        return look.ringed ? appearance.color(look.ringTone) : nil
    }

    private var opacity: Double {
        if look.dimmed ?? look.disabled { return Tokens.Opacity.disabled }
        return hovering ? 1 : look.rest
    }

    var body: some View {
        Button(action: action) {
            face
                .frame(width: CGFloat(look.side), height: CGFloat(look.side))
                .foregroundStyle(foreground)
                .background(Circle().fill(fill))
                .ring(Circle(), ring)
                .overlay(alignment: .topTrailing) { if look.alert { AlertDot() } }
                .contentShape(Circle())
                .opacity(opacity)
        }
        .buttonStyle(PressScaleButtonStyle(scale: look.disabled || !look.pressed || headTool ? 1 : Tokens.Scale.pressButton))
        .disabled(look.disabled)
        .help(Text(verbatim: help))
        .accessibilityLabel(Text(verbatim: help))
        .onHover { hovering = $0 }
        .animation(appearance.ease(Tokens.Duration.hover), value: live)
        .animation(appearance.ease(Tokens.Duration.hover), value: look.plate)
    }
}

public struct Glyph: View {
    let path: IconPath
    let size: Double
    let stroke: Double

    public init(_ glyph: Icon, size: Double = Tokens.Size.icon, stroke: Double = Tokens.Size.iconStroke) {
        self.init(path: glyph.path, size: size, stroke: stroke)
    }

    public init(path: IconPath, size: Double = Tokens.Size.icon, stroke: Double = Tokens.Size.iconStroke) {
        self.path = path
        self.size = size
        self.stroke = stroke
    }

    public var body: some View {
        GlyphOutline(icon: path)
            .stroke(style: StrokeStyle(lineWidth: CGFloat(stroke * size / Tokens.Size.iconBox), lineCap: .round, lineJoin: .round))
            .frame(width: CGFloat(size), height: CGFloat(size))
    }
}

extension Glyph {
    public static func small(_ glyph: Icon) -> Glyph {
        Glyph(glyph, size: Tokens.Size.iconSmall, stroke: Tokens.Size.iconSmallStroke)
    }

    public static func tiny(_ glyph: Icon) -> Glyph {
        Glyph(glyph, size: Tokens.Size.iconTiny, stroke: Tokens.Size.iconTinyStroke)
    }
}

public struct GlyphOutline: Shape {
    let icon: IconPath

    public init(icon: IconPath) {
        self.icon = icon
    }

    public func path(in rect: CGRect) -> Path {
        let scale = rect.width / CGFloat(Tokens.Size.iconBox)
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
                Glyph(.chevron, size: Tokens.Size.iconSmall, stroke: Tokens.Size.iconSmallStroke)
            }
            .font(.face(Tokens.TextSize.body))
            .foregroundStyle(appearance.color(\.ink))
            .padding(.leading, CGFloat(Tokens.Spacing.step12))
            .padding(.trailing, CGFloat(Tokens.Spacing.step8))
            .frame(height: CGFloat(Tokens.Size.controlHeight))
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
