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
        DragImage {
            HStack(spacing: Raster.markGap) {
                PictureMark(image: item.picture(images), path: item.glyph)
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: item.title(appearance))
                        .designText(\.ink, Tokens.TextStyle.bodyEmphasis)
                        .lineLimit(1)
                    Text(verbatim: Format.join([appearance.item(item.position, ""), item.quantityText]))
                        .designText(\.inkTertiary, Tokens.TextStyle.caption)
                        .lineLimit(1)
                }
            }
        }
    }
}
