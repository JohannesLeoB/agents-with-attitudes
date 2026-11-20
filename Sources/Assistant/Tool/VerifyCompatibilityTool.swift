import Foundation

public struct VerifyCompatibilityTool: ToolPort {
    static let limitKind = "requires_limit"

    private let stock: any StockDetailPort

    public init(stock: any StockDetailPort) {
        self.stock = stock
    }

    public static let toolName = "verify_compatibility"

    public var name: String { Self.toolName }
    public var access: ToolAccess { .read }
    public var privacy: PrivacyCategory { .catalogEstimate }
    public var kit: ToolKit { .stock }
    public var manifestID: String { "ASSISTANT_STOCK" }
    public var runningKey: String { "assistant.running.verify_compatibility" }
    public var parameters: [ToolParameter] {
        [ToolParameter("source", kind: .integer, required: true), ToolParameter("load", kind: .integer, required: true)]
    }

    enum Verdict: String {
        case fits, fails, open
    }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        guard let sourcePosition = input.integer("source"), let loadPosition = input.integer("load") else {
            return .failure("assistant.stock.pair.noPair")
        }
        guard let source = await stock.detail(position: sourcePosition) else { return .failure("assistant.stock.item.notFound", String(sourcePosition)) }
        guard let load = await stock.detail(position: loadPosition) else { return .failure("assistant.stock.item.notFound", String(loadPosition)) }
        let limits = await stock.links(of: loadPosition, kind: Self.limitKind, limit: .max).filter(\.outgoing)
        var lines: [Phrase] = []
        var verdicts: [Verdict] = []
        let s = "#\(source.position) \(source.name)"
        let l = "#\(load.position) \(load.name)"

        switch (source.voltageV, load.voltageV) {
        case (let supply?, let need?) where supply == need:
            verdicts.append(.fits)
            lines.append(.make("assistant.verify.voltage.same", Self.unit(supply, "V")))
        case (let supply?, let need?):
            verdicts.append(.fails)
            lines.append(.make("assistant.verify.voltage.differs", s, Self.unit(supply, "V"), l, Self.unit(need, "V")))
        case (let supply, let need):
            verdicts.append(.open)
            if supply == nil { lines.append(.make("assistant.verify.voltage.missing", s)) }
            if need == nil { lines.append(.make("assistant.verify.voltage.missing", l)) }
        }

        switch (source.currentA, load.currentA) {
        case (let supply?, let need?) where supply >= need:
            verdicts.append(.fits)
            lines.append(.make("assistant.verify.current.enough", s, Self.unit(supply, "A"), l, Self.unit(need, "A")))
        case (let supply?, let need?):
            verdicts.append(.fails)
            lines.append(.make("assistant.verify.current.short", s, Self.unit(supply, "A"), l, Self.unit(need, "A")))
        case (let supply, let need):
            verdicts.append(.open)
            if supply == nil { lines.append(.make("assistant.verify.current.missing", s)) }
            if need == nil { lines.append(.make("assistant.verify.current.missing", l)) }
        }

        if limits.isEmpty {
            lines.append(.make("assistant.verify.limit.none", l))
        } else if limits.contains(where: { $0.position == source.position }) {
            verdicts.append(.fits)
            lines.append(.make("assistant.verify.limit.given", l, s))
        } else {
            verdicts.append(.fails)
            lines.append(.make("assistant.verify.limit.missing", l, s, limits.map { "#\($0.position) \($0.name)" }.joined(separator: ", ")))
        }

        let verdict: Verdict = verdicts.contains(.fails) ? .fails : verdicts.contains(.open) ? .open : .fits
        return ToolResult(lines: [.make("assistant.verify." + verdict.rawValue, s, l)] + lines)
    }

    static func unit(_ value: Double, _ unit: String) -> String {
        "\(StockPairEngine.number(value) ?? "") \(unit)"
    }
}
