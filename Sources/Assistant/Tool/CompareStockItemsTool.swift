import Foundation

public struct CompareStockItemsTool: ToolPort {
    private let stock: any StockDetailPort

    public init(stock: any StockDetailPort) {
        self.stock = stock
    }

    public static let toolName = "compare_stock_items"

    public var name: String { Self.toolName }
    public var access: ToolAccess { .read }
    public var privacy: PrivacyCategory { .catalogEstimate }
    public var kit: ToolKit { .stock }
    public var manifestID: String { "ASSISTANT_STOCK" }
    public var activityKey: String { "assistant.activity.stock" }
    public var parameters: [ToolParameter] {
        [ToolParameter("position_a", kind: .integer, required: true), ToolParameter("position_b", kind: .integer, required: true)]
    }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        guard let first = input.integer("position_a"), let second = input.integer("position_b") else {
            return .failure("assistant.stock.pair.noPair")
        }
        guard let a = await stock.detail(position: first) else { return ToolResult(.make("assistant.stock.item.notFound", String(first))) }
        guard let b = await stock.detail(position: second) else { return ToolResult(.make("assistant.stock.item.notFound", String(second))) }
        let links = await stock.links(of: first, kind: nil, limit: .max)
        return ToolResult(lines: StockDetailEngine.pairLines(a, b, StockPairEngine.compare(a, b, links: links)))
    }
}
