import AppKit
import Chrome
import Design
import Shell
import Stash

@MainActor
extension Item {
    func title(_ appearance: Appearance) -> String {
        name.isEmpty ? appearance.string("stash.item.unnamed") : name
    }

    func countText(_ appearance: Appearance) -> String {
        isQuantityConfirmed ? quantityText : appearance.format("stash.quantity.estimated", quantityText)
    }

    var glyph: IconPath {
        StashGlyph.path(ImageStore.symbolName(sfSymbol, category: mainCategory)) ?? Icon.folder.path
    }

    var picture: NSImage? { ImageStore.image(named: imageFile) }

    var pictureURL: URL? {
        imageFile.isEmpty ? nil : ImageStore.folder.appendingPathComponent(imageFile)
    }

    var placeLine: String { StashText.join(["#" + String(position), container, mainCategory]) }
}

extension String {
    var capitalizedFirst: String { String(prefix(1)).uppercased() + String(dropFirst()) }
}
