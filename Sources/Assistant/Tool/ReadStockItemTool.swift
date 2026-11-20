import Foundation

public struct ReadStockItemTool: ToolPort {
    private let stock: any StockDetailPort

    public init(stock: any StockDetailPort) {
        self.stock = stock
    }

    public static let toolName = "read_stock_item"

    public var name: String { Self.toolName }
    public var access: ToolAccess { .read }
    public var privacy: PrivacyCategory { .catalogEstimate }
    public var kit: ToolKit { .stock }
    public var manifestID: String { "ASSISTANT_STOCK" }
    public var activityKey: String { "assistant.activity.stock" }
    public var parameters: [ToolParameter] { [ToolParameter("position", kind: .integer, required: true)] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        guard let position = input.integer("position") else { return .failure("assistant.stock.item.noPosition") }
        guard let detail = await stock.detail(position: position) else { return ToolResult(.make("assistant.stock.item.notFound", String(position))) }
        return ToolResult(lines: StockDetailEngine.lines(detail))
    }
}
