import Foundation

public struct CartItem: Codable, Hashable, Sendable {
    public var place: String
    public var position: Int
    public var quantity: Int

    public init(place: String, position: Int, quantity: Int) {
        self.place = place
        self.position = position
        self.quantity = quantity
    }
}

public struct CartLine {
    public let title: String
    public let meta: String
    public let open: @MainActor () -> Void

    public init(title: String, meta: String, open: @escaping @MainActor () -> Void) {
        self.title = title
        self.meta = meta
        self.open = open
    }
}
