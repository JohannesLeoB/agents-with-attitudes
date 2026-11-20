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
        PictureTile(image: item.picture(images), path: item.glyph, title: Text(verbatim: item.title(appearance)),
                    meta: Text(verbatim: Format.join([appearance.item(item.position, ""), item.container])),
                    badge: Text(verbatim: item.countText(appearance)), selected: selected)
            .help(Text(verbatim: item.title(appearance)))
    }
}
