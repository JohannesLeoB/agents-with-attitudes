import Design
import Shell
import SwiftUI

public struct DeckToggle<Glyph: View>: View {
    let open: Bool
    let alert: Bool
    let help: String
    let glyph: Glyph
    let action: () -> Void

    public init(open: Bool, alert: Bool, help: String, @ViewBuilder glyph: () -> Glyph, action: @escaping () -> Void) {
        self.open = open
        self.alert = alert
        self.help = help
        self.glyph = glyph()
        self.action = action
    }

    public var body: some View {
        SymbolFace(help: help, look: SymbolLook(alert: alert), action: action) { glyph }
            .accessibilityAddTraits(open ? .isSelected : [])
    }
}
