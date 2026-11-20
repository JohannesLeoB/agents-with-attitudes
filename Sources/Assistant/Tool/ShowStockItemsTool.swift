import Foundation

public struct ShowStockItemsTool: ToolPort {
    private let stock: any StockViewPort

    public init(stock: any StockViewPort) {
        self.stock = stock
    }

    public static let toolName = "show_stock_items"

    public var name: String { Self.toolName }
    public var access: ToolAccess { .read }
    public var privacy: PrivacyCategory { .catalogEstimate }
    public var kit: ToolKit { .stock }
    public var manifestID: String { "ASSISTANT_STOCK" }
    public var activityKey: String { "assistant.activity.stock" }
    public var parameters: [ToolParameter] { [ToolParameter("positions")] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let positions = Self.positions(in: input.text("positions"))
        guard !positions.isEmpty else {
            _ = await stock.show(positions: [])
            return ToolResult(.make("assistant.stock.show.cleared"))
        }
        let shown = await stock.show(positions: positions)
        guard shown > 0 else { return ToolResult(.make("assistant.stock.show.none")) }
        return ToolResult(.make("assistant.stock.show.done", String(shown)))
    }

    static func positions(in text: String) -> [Int] {
        var found: [Int] = []
        for token in text.components(separatedBy: CharacterSet.decimalDigits.inverted) {
            guard let number = Int(token), number > 0, !found.contains(number) else { continue }
            found.append(number)
        }
        return found
    }
}
