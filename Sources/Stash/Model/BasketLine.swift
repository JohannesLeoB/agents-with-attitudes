import Foundation
import SwiftData

@Model
public final class BasketLine {
    @Attribute(originalName: "korbUID") public var basketUID: UUID = UUID()
    @Attribute(originalName: "pos") public var position: Int = 0
    public var qty: Int = 1

    public init(basketUID: UUID, position: Int, qty: Int) {
        self.basketUID = basketUID
        self.position = position
        self.qty = qty
    }
}
