import AppKit
import Design
import Shell
import SwiftUI

public struct RowAction: View {
    @Environment(\.rowSelected) private var selected
    let help: String
    let glyph: Icon
    let action: () -> Void

    public init(help: String, glyph: Icon, action: @escaping () -> Void) {
        self.help = help
        self.glyph = glyph
        self.action = action
    }

    public var body: some View {
        SymbolButton(help: help, glyph: glyph, tone: InkSet.of(selected).secondary, hoverTone: selected ? \.onInverse : \.ink,
                     plate: selected ? \.inverse : \.lane, ringTone: selected ? \.onInverseLine : \.lineStrong, hover: .tint, action: action)
            .preference(key: RowActionsOffered.self, value: [RowActionsOffered.Offer(help: help, glyph: glyph, action: action)])
    }
}

/// The actions a row shows on hover, gathered so a right click offers the same ones as a menu.
struct RowActionsOffered: PreferenceKey {
    struct Offer {
        let help: String
        let glyph: Icon
        let action: () -> Void
    }

    static var defaultValue: [Offer] { [] }

    static func reduce(value: inout [Offer], nextValue: () -> [Offer]) {
        value += nextValue()
    }
}
