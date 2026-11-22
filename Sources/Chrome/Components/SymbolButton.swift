import AppKit
import Design
import Shell
import SwiftUI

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
    @Environment(\.isEnabled) private var isEnabled
    let help: String
    let look: SymbolLook
    let action: () -> Void
    @ViewBuilder let face: Face
    @State private var hovering = false

    private var off: Bool { look.disabled || !isEnabled }

    private var live: Bool { hovering && !off }

    private var reaction: SymbolHover { headTool ? .none : look.hover }

    private var foreground: AnyShapeStyle {
        if look.selected { return AnyShapeStyle(appearance.color(\.onInverse)) }
        if let ink = look.ink { return AnyShapeStyle(ink) }
        let key = live && reaction != .none ? look.hoverTone ?? look.tone : look.tone
        return key.map { AnyShapeStyle(appearance.color($0)) } ?? AnyShapeStyle(.foreground)
    }

    private var fill: Color {
        if live && reaction == .fill { return appearance.color(look.hoverFill) }
        return look.plate.map { appearance.color($0) } ?? Color.clear
    }

    private var ring: Color? {
        if look.selected { return nil }
        if live && reaction == .ring { return appearance.color(\.inkTertiary) }
        return look.ringed ? appearance.color(look.ringTone) : nil
    }

    private var opacity: Double {
        if look.dimmed ?? off { return Tokens.Opacity.disabled }
        return hovering ? 1 : look.rest
    }

    var body: some View {
        Button(action: action) {
            face
                .frame(width: CGFloat(look.side), height: CGFloat(look.side))
                .foregroundStyle(foreground)
                .background(Circle().fill(fill))
                .background {
                    Circle()
                        .fill(appearance.color(\.inverse))
                        .scaleEffect(look.selected ? 1 : Tokens.Scale.bloomFrom)
                        .opacity(look.selected ? 1 : 0)
                        .animation(appearance.ease(Tokens.Duration.bloom, Tokens.Easing.bloom), value: look.selected)
                }
                .ring(Circle(), ring)
                .overlay(alignment: .topTrailing) { if look.alert { AlertDot() } }
                .contentShape(Circle())
                .opacity(opacity)
        }
        .buttonStyle(PressScaleButtonStyle(scale: off || !look.pressed || headTool ? 1 : Tokens.Scale.pressButton))
        .disabled(look.disabled)
        .help(Text(verbatim: help))
        .accessibilityLabel(Text(verbatim: help))
        .onHover { hovering = $0 }
        .animation(appearance.ease(Tokens.Duration.hover), value: live)
        .animation(appearance.ease(Tokens.Duration.hover), value: look.plate)
    }
}
