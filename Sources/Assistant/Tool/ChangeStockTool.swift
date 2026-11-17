import Foundation

public struct ChangeStockTool: ToolPort {
    private let stock: any StockDetailPort

    public init(stock: any StockDetailPort) {
        self.stock = stock
    }

    public var name: String { "change_stock" }
    public var access: ToolAccess { .propose }
    public var privacy: PrivacyCategory { .catalogCalculation }
    public var manifestID: String { "ASSISTANT_STOCK" }
    public var activityKey: String { "assistant.activity.stock" }
    public var parameters: [ToolParameter] {
        [ToolParameter("aktion", required: true), ToolParameter("position", kind: .integer), ToolParameter("menge", kind: .integer),
         ToolParameter("ziel"), ToolParameter("felder")]
    }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        guard let kind = StockChange.Kind(rawValue: input.text("aktion").lowercased()) else {
            return .failure("assistant.stock.change.badAction", input.text("aktion"))
        }
        let position = input.integer("position")
        let amount = input.integer("menge")
        let target = input.text("ziel")
        let fields = Self.fields(in: input.text("felder"))
        if kind != .create, position == nil { return .failure("assistant.stock.item.noPosition") }
        let place = await stock.place()
        var name = ""
        if let position, kind != .create {
            if let read = await stock.lastRead(), read != place { return .failure("assistant.stock.change.elsewhere") }
            guard let detail = await stock.detail(position: position) else {
                return ToolResult(.make("assistant.stock.item.notFound", String(position)), isError: true)
            }
            name = detail.name
            guard await stock.place() == place else { return .failure("assistant.stock.change.moved") }
        }
        switch kind {
        case .book where amount == nil || amount == 0, .setStock where amount == nil:
            return .failure("assistant.stock.change.noAmount")
        case .project where target.isEmpty, .status where target.isEmpty:
            return .failure("assistant.stock.change.noTarget")
        case .create where (fields["name"] ?? "").isEmpty, .update where fields.isEmpty:
            return .failure("assistant.stock.change.noFields")
        default:
            break
        }
        let change = StockChange(kind: kind, position: position, amount: amount, target: target, fields: fields,
                                 title: Self.title(kind: kind, position: position, name: name, amount: amount, target: target, fields: fields),
                                 place: place)
        return ToolResult(.make("assistant.stock.change.waiting", change.title), cards: [.stockChange(change)])
    }

    static func fields(in text: String) -> [String: String] {
        var found: [String: String] = [:]
        for part in text.components(separatedBy: CharacterSet(charactersIn: ";\n")) {
            let pair = part.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            guard pair.count == 2, !pair[0].isEmpty else { continue }
            found[pair[0].lowercased()] = pair[1]
        }
        return found
    }

    static func title(kind: StockChange.Kind, position: Int?, name: String, amount: Int?, target: String,
                      fields: [String: String]) -> String {
        let item = position.map { name.isEmpty ? "#\($0)" : "#\($0) \(name)" } ?? ""
        let count = amount ?? 1
        switch kind {
        case .book: return "\(item): Bestand \(count > 0 ? "+" : "")\(count)"
        case .setStock: return "\(item): Bestand auf \(count) setzen"
        case .basket: return "\(item): \(count)\u{00D7} in Korb \u{201E}\(target.isEmpty ? "Assistent" : target)\u{201C}"
        case .project: return "\(item): \(count)\u{00D7} ins Projekt \u{201E}\(target)\u{201C}"
        case .create: return "Neu anlegen: \(fields["name"] ?? "")"
        case .update: return "\(item): " + fields.keys.sorted().map { "\($0) \u{2192} \(fields[$0] ?? "")" }.joined(separator: ", ")
        case .status: return "\(item): Status \u{201E}\(target)\u{201C}"
        case .delete: return "\(item): löschen"
        }
    }
}
