import Foundation

public struct SearchStockTool: ToolPort {
    private let stock: any StockSearchPort

    public init(stock: any StockSearchPort) {
        self.stock = stock
    }

    public static let toolName = "search_stock"

    public var name: String { Self.toolName }
    public var access: ToolAccess { .read }
    public var privacy: PrivacyCategory { .catalogEstimate }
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
