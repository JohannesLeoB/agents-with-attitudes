import Foundation
import SwiftData

@Model
final class StockEntry {
    @Attribute(originalName: "itemPos") var itemPosition: Int = 0
    var date: Date = Date()
    var who: String = ""
    var text: String = ""
    var delta: Int = 0
    var after: Int = 0

    var reverted: Bool = false

    var isUndo: Bool = false

    init(itemPosition: Int, who: String, text: String, delta: Int, after: Int, isUndo: Bool = false) {
        self.itemPosition = itemPosition
        self.who = who
        self.text = text
        self.delta = delta
        self.after = after
        self.isUndo = isUndo
    }
}

@Model
final class Attachment {
    @Attribute(originalName: "itemPos") var itemPosition: Int = 0
    var filename: String = ""
    var title: String = ""
    var added: Date = Date()

    init(itemPosition: Int, filename: String, title: String) {
        self.itemPosition = itemPosition
        self.filename = filename
        self.title = title
    }
}

@Model
final class BomLine {
    @Attribute(originalName: "parentPos") var parentPosition: Int = 0
    @Attribute(originalName: "childPos") var childPosition: Int = 0
    var qty: Int = 1

    init(parentPosition: Int, childPosition: Int, qty: Int) {
        self.parentPosition = parentPosition
        self.childPosition = childPosition
        self.qty = qty
    }
}

@Model
final class Basket {
    var uid: UUID = UUID()
    @Attribute(originalName: "bezeichnung") var name: String = ""
    var created: Date = Date()

    init(name: String) { self.name = name }
}

@Model
final class BasketLine {
    @Attribute(originalName: "korbUID") var basketUID: UUID = UUID()
    @Attribute(originalName: "pos") var position: Int = 0
    var qty: Int = 1

    init(basketUID: UUID, position: Int, qty: Int) {
        self.basketUID = basketUID
        self.position = position
        self.qty = qty
    }
}

@Model
final class Checkout {
    var uid: UUID = UUID()
    @Attribute(originalName: "belegNr") var receiptNumber: Int = 0
    var date: Date = Date()
    @Attribute(originalName: "empfaenger") var recipient: String = ""
    var note: String = ""
    @Attribute(originalName: "korbName") var basketName: String = ""
    var reverted: Bool = false
    var revertedDate: Date?

    init(receiptNumber: Int, recipient: String, note: String, basketName: String) {
        self.receiptNumber = receiptNumber
        self.recipient = recipient
        self.note = note
        self.basketName = basketName
    }
}

@Model
final class CheckoutLine {
    @Attribute(originalName: "ausgabeUID") var checkoutUID: UUID = UUID()
    @Attribute(originalName: "pos") var position: Int = 0
    var qty: Int = 1

    var name: String = ""

    init(checkoutUID: UUID, position: Int, qty: Int, name: String) {
        self.checkoutUID = checkoutUID
        self.position = position
        self.qty = qty
        self.name = name
    }
}
