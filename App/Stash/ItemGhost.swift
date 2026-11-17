import Chrome
import Design
import Stash
import SwiftUI

struct ItemGhost: View {
    @Environment(\.appearance) private var appearance
    let item: Item

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.card), style: .continuous)
        HStack(spacing: Raster.markGap) {
            PictureMark(image: item.picture, path: item.glyph)
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: item.title(appearance))
                    .designText(\.ink, size: Tokens.TextSize.body, weight: .medium)
                    .lineLimit(1)
                Text(verbatim: StashText.join(["#" + String(item.position), item.quantityText]))
                    .designText(\.inkTertiary, size: Tokens.TextSize.small)
                    .lineLimit(1)
            }
        }
        .padding(CGFloat(Tokens.Spacing.step8))
        .frame(width: CGFloat(Tokens.Size.laneRestWidth), alignment: .leading)
        .background(appearance.color(\.sheet), in: shape)
        .overlay(shape.strokeBorder(appearance.color(\.ghostRing), lineWidth: CGFloat(Tokens.Size.hairline)))
        .shadow(color: appearance.color(\.ghostShadow), radius: CGFloat(Tokens.Size.ghostShadowBlur / 2), y: CGFloat(Tokens.Size.ghostShadowOffset))
        .padding(CGFloat(Tokens.Spacing.step12))
    }
}
