import Foundation
import SwiftData

@Model
public final class Checkout {
    public var uid: UUID = UUID()
    @Attribute(originalName: "belegNr") public var number: Int = 0
    public var date: Date = Date()
    @Attribute(originalName: "empfaenger") public var recipient: String = ""
    public var note: String = ""
    @Attribute(originalName: "korbName") public var basketName: String = ""
    public var reverted: Bool = false
    public var revertedDate: Date?

    public static func label(_ number: Int) -> String { String(format: "%04d", number) }

    public init(number: Int, recipient: String, note: String, basketName: String) {
        self.number = number
        self.recipient = recipient
        self.note = note
        self.basketName = basketName
    }
}
