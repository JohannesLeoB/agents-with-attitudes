import AppKit
import Chrome
import Core
import Design
import Shell
import Stash

@MainActor
extension Item {
    func title(_ appearance: Appearance) -> String {
        name.isEmpty ? appearance.string("stash.unnamed") : name
    }

    func countText(_ appearance: Appearance) -> String {
        isQuantityConfirmed ? quantityText : appearance.format("stash.quantity.estimated", quantityText)
    }

    var glyph: IconPath { MainCategory.icon(for: mainCategory).path }

    func picture(_ images: ImageStore) -> NSImage? { images.image(named: imageFile) }

    func pictureURL(_ images: ImageStore) -> URL? { imageFile.isEmpty ? nil : images.url(of: imageFile) }

    func placeLine(_ appearance: Appearance) -> String { Format.join([appearance.item(position, ""), container, mainCategory]) }
}
