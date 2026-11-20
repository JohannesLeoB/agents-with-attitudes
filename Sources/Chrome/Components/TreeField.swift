import Design
import Shell
import SwiftUI

public struct TreeField<Field: View, Trailing: View>: View {
    @Environment(\.appearance) private var appearance
    let level: Int
    let glyph: Icon
    let keepsTrailing: Bool
    let field: Field
    let trailing: Trailing
    @State private var hovering = false

    public init(level: Int, glyph: Icon, keepsTrailing: Bool = true, @ViewBuilder field: () -> Field, @ViewBuilder trailing: () -> Trailing) {
        self.level = level
        self.glyph = glyph
        self.keepsTrailing = keepsTrailing
        self.field = field()
        self.trailing = trailing()
    }

    public var body: some View {
        let shown = keepsTrailing || hovering
        HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            Color.clear.frame(width: Raster.indent(level), height: 0)
            Color.clear.frame(width: CGFloat(Tokens.Spacing.step12), height: 0)
            Glyph(glyph, size: Tokens.Size.iconBox)
                .foregroundStyle(appearance.color(\.inkSecondary))
            field
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: CGFloat(Tokens.Spacing.step4)) { trailing }
                .opacity(shown ? 1 : 0)
                .allowsHitTesting(shown)
        }
        .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
        .frame(height: Raster.row)
        .onHover { hovering = $0 }
        .animation(appearance.ease(Tokens.Duration.hover), value: shown)
    }
}
