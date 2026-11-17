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

    public var reasonRaw: String = ""

    public init(itemPosition: Int, who: String, reason: StockReason, text: String, delta: Int, after: Int, isUndo: Bool = false) {
        self.itemPosition = itemPosition
        self.who = who
        self.reasonRaw = reason.rawValue
        self.text = text
        self.delta = delta
        self.after = after
        self.isUndo = isUndo
    }

    public var reason: StockReason? { StockReason(rawValue: reasonRaw) }
}
