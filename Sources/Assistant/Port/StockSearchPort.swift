import Foundation

public struct StockLine: Sendable, Equatable {
    public let position: Int
    public let name: String
    public let quantity: Int
    public let unit: String
    public let minimum: Int
    public let container: String
    public let category: String

    public init(position: Int, name: String, quantity: Int, unit: String, minimum: Int, container: String, category: String) {
        self.position = position
        self.name = name
        self.quantity = quantity
        self.unit = unit
        self.minimum = minimum
        self.container = container
        self.category = category
    }
}

public protocol StockSearchPort: Sendable {
    func search(_ query: String, limit: Int) async -> [StockLine]
    func belowMinimum(limit: Int) async -> [StockLine]
}
