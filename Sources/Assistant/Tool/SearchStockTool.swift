import Foundation

enum StockLineEngine {
    static func phrase(_ line: StockLine) -> Phrase {
        var text = "\u{2022} #\(line.position) \(line.name): \(line.quantity) \(line.unit)"
        if line.minimum > 0 { text += " (min. \(line.minimum))" }
        if line.container.isEmpty == false { text += ", \(line.container)" }
        return .raw(text)
    }
}

public struct SearchStockTool: ToolPort {
    private let stock: any StockSearchPort

    public init(stock: any StockSearchPort) {
        self.stock = stock
    }

    public var name: String { "search_stock" }
    public var access: ToolAccess { .read }
    public var privacy: PrivacyCategory { .catalogCalculation }
    public var kit: ToolKit { .stock }
    public var manifestID: String { "ASSISTANT_STOCK" }
    public var activityKey: String { "assistant.activity.stock" }
    public var parameters: [ToolParameter] { [ToolParameter("query", required: true)] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let query = input.text("query")
        guard query.isEmpty == false else { return .failure("assistant.stock.noQuery") }
        let found = await stock.search(query, limit: .max)
        guard found.isEmpty == false else { return ToolResult(.make("assistant.stock.none", query)) }
        return ToolResult(lines: found.map(StockLineEngine.phrase))
    }
}

public struct LowStockTool: ToolPort {
    private let stock: any StockSearchPort

    public init(stock: any StockSearchPort) {
        self.stock = stock
    }

    public var name: String { "list_low_stock" }
    public var access: ToolAccess { .read }
    public var privacy: PrivacyCategory { .catalogCalculation }
    public var kit: ToolKit { .stock }
    public var manifestID: String { "ASSISTANT_STOCK" }
    public var activityKey: String { "assistant.activity.stock" }
    public var parameters: [ToolParameter] { [] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let found = await stock.belowMinimum(limit: .max)
        guard found.isEmpty == false else { return ToolResult(.make("assistant.stock.nothingLow")) }
        return ToolResult(lines: found.map(StockLineEngine.phrase))
    }
}
