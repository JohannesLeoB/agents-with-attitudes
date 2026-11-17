import Foundation
import SwiftData

@Model
public final class StockEntry {
    @Attribute(originalName: "itemPos") public var itemPosition: Int = 0
    public var date: Date = Date()
    public var who: String = ""
    public var text: String = ""
    public var delta: Int = 0
    public var after: Int = 0

    public var reverted: Bool = false

    public var isUndo: Bool = false

    public init(itemPosition: Int, who: String, text: String, delta: Int, after: Int, isUndo: Bool = false) {
        self.itemPosition = itemPosition
        self.who = who
        self.text = text
        self.delta = delta
        self.after = after
        self.isUndo = isUndo
    }
}
