import Foundation

public protocol StockPort: Sendable {
    func current() async -> WarehouseResult
}
