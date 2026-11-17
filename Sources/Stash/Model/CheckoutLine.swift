import Foundation
import SwiftData

@Model
public final class CheckoutLine {
    @Attribute(originalName: "ausgabeUID") public var checkoutUID: UUID = UUID()
    @Attribute(originalName: "pos") public var position: Int = 0
    public var qty: Int = 1

    public var name: String = ""

    public init(checkoutUID: UUID, position: Int, qty: Int, name: String) {
        self.checkoutUID = checkoutUID
        self.position = position
        self.qty = qty
        self.name = name
    }
}
