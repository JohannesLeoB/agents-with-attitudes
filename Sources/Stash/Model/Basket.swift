import Foundation
import SwiftData

@Model
public final class Basket {
    public var uid: UUID = UUID()
    @Attribute(originalName: "bezeichnung") public var name: String = ""
    public var created: Date = Date()

    public init(name: String) { self.name = name }
}
