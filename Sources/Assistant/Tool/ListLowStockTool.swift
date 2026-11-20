import Foundation

public struct ListLowStockTool: ToolPort {
    private let stock: any StockSearchPort

    public init(stock: any StockSearchPort) {
        self.stock = stock
    }

    public static let toolName = "list_low_stock"

    public var name: String { Self.toolName }
    public var access: ToolAccess { .read }
    public var privacy: PrivacyCategory { .catalogEstimate }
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
