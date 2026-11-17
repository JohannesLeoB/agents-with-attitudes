import Foundation

enum StockDetailEngine {
    static func lines(_ detail: StockDetail) -> [Phrase] {
        var result: [Phrase] = []
        var head = "\u{2022} #\(detail.position) \(detail.name): \(detail.quantity) \(detail.unit)"
        if detail.minimum > 0 { head += " (min. \(detail.minimum))" }
        if !detail.container.isEmpty { head += ", \(detail.container)" }
        let category = [detail.category, detail.subcategory].filter { !$0.isEmpty }.joined(separator: " \u{203A} ")
        if !category.isEmpty { head += ", \(category)" }
        result.append(.raw(head))
        result.append(.make("assistant.stock.item.electrical", unit(detail.voltageV, "V"), unit(detail.currentA, "A")))
        let facts: [(String, String)] = [
            ("Parameter", detail.electricalNote), ("Hersteller", detail.manufacturer), ("Typ", detail.modelType),
            ("Bauform", detail.dimensions), ("Rastermaß", unitOrEmpty(detail.pitchMM, "mm")), ("Tags", detail.tags),
        ]
        for (label, value) in facts where !value.isEmpty { result.append(.raw("\(label): \(value)")) }
        for key in detail.extras.keys.sorted() { result.append(.raw("\(key): \(detail.extras[key] ?? "")")) }
        return result
    }

    static func linkLine(_ link: StockLink) -> Phrase {
        var text = "\u{2022} \(link.label) #\(link.position)"
        if !link.name.isEmpty { text += " \(link.name)" }
        if !link.note.isEmpty { text += " (\(link.note))" }
        return .raw(text)
    }

    static func pairLines(_ a: StockDetail, _ b: StockDetail, _ comparison: PairComparison) -> [Phrase] {
        let pa = String(a.position), pb = String(b.position)
        var result: [Phrase] = []
        switch comparison.voltage.state {
        case .same: result.append(.make("assistant.stock.pair.voltage.same", pa, dash(a.voltageV, "V"), pb, dash(b.voltageV, "V")))
        case .differs: result.append(.make("assistant.stock.pair.voltage.differs", pa, dash(a.voltageV, "V"), pb, dash(b.voltageV, "V")))
        case .unknown: result.append(.make("assistant.stock.pair.voltage.unknown", pa, dash(a.voltageV, "V"), pb, dash(b.voltageV, "V")))
        }
        result.append(.make("assistant.stock.pair.current", pa, dash(a.currentA, "A"), pb, dash(b.currentA, "A")))
        if comparison.links.isEmpty {
            result.append(.make("assistant.stock.pair.links.none", pa, pb))
        } else {
            result.append(.make("assistant.stock.pair.links", pa, pb))
            result.append(contentsOf: comparison.links.map(linkLine))
        }
        return result
    }

    private static func unit(_ value: Double?, _ unit: String) -> String { dash(value, unit) }

    private static func dash(_ value: Double?, _ unit: String) -> String {
        StockPairEngine.number(value).map { "\($0) \(unit)" } ?? "\u{2013}"
    }

    private static func unitOrEmpty(_ value: Double?, _ unit: String) -> String {
        StockPairEngine.number(value).map { "\($0) \(unit)" } ?? ""
    }
}

public struct StockItemTool: ToolPort {
    private let stock: any StockDetailPort

    public init(stock: any StockDetailPort) {
        self.stock = stock
    }

    public var name: String { "read_stock_item" }
    public var access: ToolAccess { .read }
    public var privacy: PrivacyCategory { .catalogCalculation }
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

public struct StockLinksTool: ToolPort {
    private let stock: any StockDetailPort

    public init(stock: any StockDetailPort) {
        self.stock = stock
    }

    public var name: String { "list_stock_links" }
    public var access: ToolAccess { .read }
    public var privacy: PrivacyCategory { .catalogCalculation }
    public var kit: ToolKit { .stock }
    public var manifestID: String { "ASSISTANT_STOCK" }
    public var activityKey: String { "assistant.activity.stock" }
    public var parameters: [ToolParameter] { [ToolParameter("position", kind: .integer, required: true), ToolParameter("kind")] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        guard let position = input.integer("position") else { return .failure("assistant.stock.item.noPosition") }
        let found = await stock.links(of: position, kind: input.optionalText("kind"), limit: .max)
        guard !found.isEmpty else { return ToolResult(.make("assistant.stock.links.none", String(position))) }
        return ToolResult(lines: found.map(StockDetailEngine.linkLine))
    }
}

public struct StockCompareTool: ToolPort {
    private let stock: any StockDetailPort

    public init(stock: any StockDetailPort) {
        self.stock = stock
    }

    public var name: String { "compare_stock_items" }
    public var access: ToolAccess { .read }
    public var privacy: PrivacyCategory { .catalogCalculation }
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
