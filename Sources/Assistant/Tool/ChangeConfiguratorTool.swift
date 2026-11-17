import Foundation

public struct ChangeConfiguratorTool: ToolPort {
    private let draws: any DrawsPort

    public init(draws: any DrawsPort) {
        self.draws = draws
    }

    public var name: String { "change_configurator" }
    public var access: ToolAccess { .write }
    public var privacy: PrivacyCategory { .projects }
    public var kit: ToolKit { .projects }
    public var parameters: [ToolParameter] {
        [ToolParameter("action", required: true), ToolParameter("segments"), ToolParameter("position", kind: .integer),
         ToolParameter("width", kind: .integer), ToolParameter("code"), ToolParameter("target", kind: .integer),
         ToolParameter("zone", kind: .integer)]
    }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        guard let before = await draws.view() else { return .failure("assistant.draws.none") }
        let action = input.text("action").lowercased()
        let position = input.integer("position").map { $0 - 1 } ?? before.selected
        let edit: DrawsEdit
        switch action {
        case "set_segments":
            guard let text = input.optionalText("segments") else { return .failure("assistant.draws.missing", "segments") }
            edit = .shorthand(text)
        case "insert_segment":
            let code = input.optionalText("code") ?? ""
            guard let width = input.integer("width") ?? before.library.first(where: { $0.code == code })?.width else {
                return .failure("assistant.draws.missing", "width")
            }
            let at = input.integer("position").map { $0 - 1 } ?? before.segments.count
            edit = .insert(width: width, code: code, at: at)
        case "width":
            guard let width = input.integer("width") else { return .failure("assistant.draws.missing", "width") }
            edit = .width(index: position, width: width)
        case "move_segment":
            guard let target = input.integer("target") else { return .failure("assistant.draws.missing", "target") }
            edit = .move(from: position, to: target - 1)
        case "duplicate_segment":
            edit = .duplicate(position)
        case "delete_segment":
            edit = .remove(position)
        case "select_zone":
            guard let zone = input.integer("zone") else { return .failure("assistant.draws.missing", "zone") }
            edit = .zone(zone - 1)
        case "add_zone":
            edit = .addZone
        default:
            return .failure("assistant.draws.unknownAction", action)
        }
        guard let after = await draws.apply(edit) else { return .failure("assistant.draws.none") }
        return ToolResult(lines: [.make("assistant.draws.changed", before.shorthand, after.shorthand)] + DrawsLines.describe(after))
    }
}
