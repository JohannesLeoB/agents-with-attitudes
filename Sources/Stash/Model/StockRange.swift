import Foundation

public struct StockRange: Equatable {
    public enum Handle { case minimum, target }

    public var minimum: Int
    public var target: Int

    public init(minimum: Int, target: Int) {
        self.minimum = minimum
        self.target = target
    }

    public func moving(_ handle: Handle, to value: Int) -> StockRange {
        let clamped = max(value, 0)
        switch handle {
        case .minimum:
            let low = min(clamped, max(target, 0))
            let result = StockRange(minimum: low, target: max(target, low))
            return target == 0 ? StockRange(minimum: clamped, target: 0) : result
        case .target:
            return StockRange(minimum: minimum, target: clamped == 0 ? 0 : max(clamped, minimum))
        }
    }

    public var isOrdered: Bool { target == 0 || DragModel.inOrder([Double(minimum), Double(target)]) }
}
