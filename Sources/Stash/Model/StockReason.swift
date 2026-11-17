import Foundation

public enum StockReason: String, CaseIterable, Identifiable, Sendable {
    case incoming
    case outgoing
    case correction
    case project

    public var id: String { rawValue }

    public var key: String { "stash.stock.reason." + rawValue }

    public static func of(_ delta: Int) -> StockReason { delta > 0 ? .incoming : .outgoing }
}
