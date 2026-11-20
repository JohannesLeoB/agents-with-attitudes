import Design
import Shell
import SwiftUI

public struct CardHeadButton: View {
    let help: String
    let glyph: Icon
    let ink: Color
    let dim: Bool
    let fills: Bool
    let pressed: Bool
    let disabled: Bool
    let action: () -> Void

    public init(help: String, glyph: Icon, ink: Color, dim: Bool = true, fills: Bool = true, pressed: Bool = true,
                disabled: Bool = false, action: @escaping () -> Void) {
        self.help = help
        self.glyph = glyph
        self.ink = ink
        self.dim = dim
        self.fills = fills
        self.pressed = pressed
        self.disabled = disabled
        self.action = action
    }

    public var body: some View {
        let look = SymbolLook(disabled: disabled, ink: ink, rest: dim ? Tokens.Opacity.closeRest : 1, ringed: false, hover: fills ? .fill : .none,
                              pressed: pressed)
        SymbolFace(help: help, look: look, action: action) { Glyph(glyph) }
    }
}
