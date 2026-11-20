import Design
import Shell
import SwiftUI

struct ChipRemove: View {
    @Environment(\.appearance) private var appearance
    let help: Text
    var tone: KeyPath<Colors, ColorValue> = \.inkTertiary
    let action: () -> Void

    var body: some View {
        let side = CGFloat(Tokens.Size.iconBox)
        Button(action: action) {
            Glyph.tiny(.close)
                .foregroundStyle(appearance.color(tone))
                .frame(width: side, height: side)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityLabel(help)
    }
}
