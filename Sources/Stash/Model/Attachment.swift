import Foundation
import SwiftData

@Model
public final class Attachment {
    @Attribute(originalName: "itemPos") public var itemPosition: Int = 0
    public var filename: String = ""
    public var title: String = ""
    public var added: Date = Date()

    public init(itemPosition: Int, filename: String, title: String) {
        self.itemPosition = itemPosition
        self.filename = filename
        self.title = title
    }
}
