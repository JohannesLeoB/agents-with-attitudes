import Foundation
import Stash

@MainActor
enum ItemPicture {
    static func choose(_ url: URL, for item: Item, images: ImageStore) {
        guard let name = try? images.importImage(from: url, position: item.position, tag: "custom") else { return }
        item.imageFile = name
    }
}
