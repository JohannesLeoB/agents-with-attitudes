import Foundation

public protocol StockViewPort: Sendable {
    func show(positions: [Int]) async -> Int
}
