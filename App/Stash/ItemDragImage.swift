import Chrome
import Core
import Design
import Stash
import SwiftUI

struct ItemDragImage: View {
    @Environment(\.appearance) private var appearance
    let item: Item
    let images: ImageStore

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.card), style: .continuous)
        HStack(spacing: Raster.markGap) {
            PictureMark(image: item.picture(images), path: item.glyph)
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: item.title(appearance))
                    .designText(\.ink, size: Tokens.TextSize.body, weight: .medium)
                    .lineLimit(1)
                Text(verbatim: Format.join(["#" + String(item.position), item.quantityText]))
                    .designText(\.inkTertiary, size: Tokens.TextSize.small)
                    .lineLimit(1)
            }
        }
        .padding(CGFloat(Tokens.Spacing.step8))
        .frame(width: CGFloat(Tokens.Size.laneRestWidth), alignment: .leading)
        .background(appearance.color(\.sheet), in: shape)
        .overlay(shape.strokeBorder(appearance.color(\.dragImageRing), lineWidth: CGFloat(Tokens.Size.hairline)))
        .shadowLayers(\.dragImage)
        .padding(CGFloat(Tokens.Spacing.step12))
    }
}
