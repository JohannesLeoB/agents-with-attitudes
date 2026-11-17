import Foundation

public struct DrawsChangeTool: ToolPort {
    private let draws: any DrawsPort

    public init(draws: any DrawsPort) {
        self.draws = draws
    }

    public var name: String { "draws_change" }
    public var access: ToolAccess { .write }
    public var privacy: PrivacyCategory { .studioKnowledge }
    public var parameters: [ToolParameter] {
        [ToolParameter("aktion", required: true), ToolParameter("segmente"), ToolParameter("position", kind: .integer),
         ToolParameter("breite", kind: .integer), ToolParameter("kuerzel"), ToolParameter("ziel", kind: .integer),
         ToolParameter("zone", kind: .integer)]
    }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        guard let before = await draws.view() else { return .failure("assistant.draws.none") }
        let action = input.text("aktion").lowercased()
        let position = input.integer("position").map { $0 - 1 } ?? before.selected
        let edit: DrawsEdit
        switch action {
        case "setzen":
            guard let text = input.optionalText("segmente") else { return .failure("assistant.draws.missing", "segmente") }
            edit = .shorthand(text)
        case "einfuegen":
            let code = input.optionalText("kuerzel") ?? ""
            guard let width = input.integer("breite") ?? before.library.first(where: { $0.code == code })?.width else {
                return .failure("assistant.draws.missing", "breite")
            }
            let at = input.integer("position").map { $0 - 1 } ?? before.segments.count
            edit = .insert(width: width, code: code, at: at)
        case "breite":
            guard let width = input.integer("breite") else { return .failure("assistant.draws.missing", "breite") }
            edit = .width(index: position, width: width)
        case "verschieben":
            guard let target = input.integer("ziel") else { return .failure("assistant.draws.missing", "ziel") }
            edit = .move(from: position, to: target - 1)
        case "duplizieren":
            edit = .duplicate(position)
        case "loeschen":
            edit = .remove(position)
        case "zone":
            guard let zone = input.integer("zone") else { return .failure("assistant.draws.missing", "zone") }
            edit = .zone(zone - 1)
        case "zone_neu":
            edit = .addZone
        default:
            return .failure("assistant.draws.unknownAction", action)
        }
        guard let after = await draws.apply(edit) else { return .failure("assistant.draws.none") }
        return ToolResult(lines: [.make("assistant.draws.changed", before.shorthand, after.shorthand)] + DrawsLines.describe(after))
    }
}
