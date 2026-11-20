import Foundation
import Stash

@MainActor
enum ItemPicture {
    static func choose(_ url: URL, for item: Item, app: StashState) -> Bool {
        do {
            item.imageFile = try app.images.importImage(from: url, position: item.position, tag: "custom")
            return true
        } catch {
            app.fail(error, title: Phrase("stash.media.picture.failed"))
            return false
        }
    }
}
