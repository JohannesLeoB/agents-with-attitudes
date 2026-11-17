import Foundation
import SwiftData

@Model
public final class BomLine {
    @Attribute(originalName: "parentPos") public var parentPosition: Int = 0
    @Attribute(originalName: "childPos") public var childPosition: Int = 0
    public var qty: Int = 1

    public init(parentPosition: Int, childPosition: Int, qty: Int) {
        self.parentPosition = parentPosition
        self.childPosition = childPosition
        self.qty = qty
    }
}
