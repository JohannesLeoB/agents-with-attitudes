import Foundation

public struct ProposeStockChangeTool: ToolPort {
    private let stock: any StockDetailPort
    private let text: any TextPort

    public init(stock: any StockDetailPort, text: any TextPort) {
        self.stock = stock
        self.text = text
    }

    public static let toolName = "propose_stock_change"
    public var name: String { Self.toolName }
    public var access: ToolAccess { .propose }
    public var privacy: PrivacyCategory { .catalogEstimate }
    public var kit: ToolKit { .stock }
    public var manifestID: String { "ASSISTANT_STOCK" }
    public var activityKey: String { "assistant.activity.stock" }
    public var parameters: [ToolParameter] {
        [ToolParameter("action", required: true), ToolParameter("position", kind: .integer), ToolParameter("quantity", kind: .integer),
         ToolParameter("target"), ToolParameter("fields"), ToolParameter("source"), ToolParameter("reason")]
    }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        guard var kind = StockChange.Kind(rawValue: input.text("action").lowercased()), kind != .project else {
            return .failure("assistant.stock.change.badAction", input.text("action"))
        }
        let reason = input.optionalText("reason")?.lowercased()
        if let reason, !StockChange.reasons.contains(reason) {
            return .failure("assistant.stock.change.badReason", reason, StockChange.reasons.joined(separator: ", "))
        }
        let position = input.integer("position")
        let amount = input.integer("quantity")
        var target = input.text("target")
        let fields = Self.fields(in: input.text("fields"))
        if kind != .create, position == nil { return .failure("assistant.stock.item.noPosition") }
        let place = await stock.place()
        var name = ""
        var archivesInstead = false
        if let position, kind != .create {
            guard let detail = await stock.detail(position: position) else {
                return ToolResult(.make("assistant.stock.item.notFound", String(position)), isError: true)
            }
            name = detail.name
            if kind == .delete, !detail.deletable {
                kind = .status
                target = StockChange.archived
                archivesInstead = true
            }
        }
        switch kind {
        case .book where amount == nil || amount == 0, .setStock where amount == nil:
            return .failure("assistant.stock.change.noAmount")
        case .status where target.isEmpty:
            return .failure("assistant.stock.change.noTarget")
        case .create where (fields["name"] ?? "").isEmpty, .update where fields.isEmpty:
            return .failure("assistant.stock.change.noFields")
        default:
            break
        }
        let change = StockChange(kind: kind, position: position, amount: amount, target: target, fields: fields,
                                 title: title(kind: kind, position: position, name: name, amount: amount, target: target, fields: fields),
                                 place: place, source: input.optionalText("source"), reason: reason)
        let waiting = archivesInstead ? "assistant.stock.change.archiveInstead" : "assistant.stock.change.waiting"
        return ToolResult(.make(waiting, change.title), cards: [.stockChange(change)])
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

    func title(kind: StockChange.Kind, position: Int?, name: String, amount: Int?, target: String, fields: [String: String]) -> String {
        func say(_ key: String, _ arguments: String...) -> String { text.text(key, arguments) }
        let item = position.map { name.isEmpty ? "#\($0)" : "#\($0) \(name)" } ?? ""
        let count = amount ?? 1
        switch kind {
        case .book, .project: return say("assistant.stock.change.title.book", item, count > 0 ? "+\(count)" : String(count))
        case .setStock: return say("assistant.stock.change.title.setStock", item, String(count))
        case .basket:
            return say("assistant.stock.change.title.basket", item, String(count),
                       target.isEmpty ? say("assistant.stock.change.title.basketDefault") : target)
        case .create: return say("assistant.stock.change.title.create", fields["name"] ?? "")
        case .update:
            return say("assistant.stock.change.title.update", item,
                       fields.keys.sorted().map { "\($0) \u{2192} \(fields[$0] ?? "")" }.joined(separator: ", "))
        case .status: return say("assistant.stock.change.title.status", item, target)
        case .delete: return say("assistant.stock.change.title.delete", item)
        }
    }
}
