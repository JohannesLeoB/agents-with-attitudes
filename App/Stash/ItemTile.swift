import AppKit
import Chrome
import Core
import Design
import Stash
import SwiftUI

struct ItemTile: View {
    @Environment(\.appearance) private var appearance
    let item: Item
    let images: ImageStore
    let selected: Bool

    var body: some View {
        ItemThumbnail(item: item, images: images, side: Tokens.Size.fileThumbWidth) { picture in
            PictureTile(image: picture, path: item.glyph, title: Text(verbatim: item.title(appearance)),
                        meta: Text(verbatim: Format.join([appearance.item(item.position, ""), item.container])),
                        badge: Text(verbatim: item.countText(appearance)), selected: selected)
        }
        .help(Text(verbatim: item.title(appearance)))
    }
}

/// An item's picture as a small thumbnail made in the background; no picture gives nil.
struct ItemThumbnail<Content: View>: View {
    let item: Item
    let images: ImageStore
    let side: Double
    @ViewBuilder let content: (NSImage?) -> Content

    var body: some View {
        if let file = item.pictureFile(images) {
            MediaThumbnail(file: file, side: side, content: content)
        } else {
            content(nil)
        }
    }
}
