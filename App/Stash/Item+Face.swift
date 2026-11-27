import AppKit
import Chrome
import Core
import Shell
import Stash

@MainActor
extension Item {
    func title(_ appearance: Appearance) -> String {
        name.isEmpty ? appearance.string("stash.unnamed") : name
    }

    func countText(_ appearance: Appearance) -> String {
        if isQuantityConfirmed { return quantityText }
        if quantity == 0 { return appearance.string("stash.quantity.uncounted") }
        return appearance.format("stash.quantity.estimated", quantityText)
    }

    var glyph: IconPath { GroupIcons.icon(for: mainCategory).path }

    func picture(_ images: ImageStore) -> NSImage? { images.image(named: imageFile) }

    func pictureURL(_ images: ImageStore) -> URL? { imageFile.isEmpty ? nil : images.url(of: imageFile) }

    func pictureFile(_ images: ImageStore) -> MediaFile? {
        imageFile.isEmpty ? nil : MediaFile(id: imageFile, url: images.url(of: imageFile), name: imageFile, folder: "", kind: .image)
    }

    func placeLine(_ appearance: Appearance) -> String { Format.join([appearance.item(position, ""), container, mainCategory]) }
}
