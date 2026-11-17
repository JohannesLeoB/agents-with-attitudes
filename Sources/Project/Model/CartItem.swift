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
