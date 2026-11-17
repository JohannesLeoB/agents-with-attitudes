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
         ToolParameter("zone", kind: .integer), ToolParameter("type"), ToolParameter("division"), ToolParameter("side"),
         ToolParameter("height", kind: .integer), ToolParameter("depth", kind: .integer)]
    }

    static let sides = ["left", "right"]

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
        case "set_width":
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
        case "set_type":
            guard let type = input.optionalText("type")?.lowercased() else { return .failure("assistant.draws.missing", "type") }
            guard let known = before.types.keys.first(where: { $0.lowercased() == type }) else {
                return .failure("assistant.draws.unknownValue", type, before.types.keys.sorted().joined(separator: ", "))
            }
            edit = .type(index: position, type: known)
        case "set_division":
            guard let division = input.optionalText("division")?.lowercased() else { return .failure("assistant.draws.missing", "division") }
            guard before.divisions.contains(division) else {
                return .failure("assistant.draws.unknownValue", division, before.divisions.joined(separator: ", "))
            }
            edit = .division(index: position, division: division)
        case "set_hinge":
            guard let side = input.optionalText("side")?.lowercased() else { return .failure("assistant.draws.missing", "side") }
            guard Self.sides.contains(side) else { return .failure("assistant.draws.unknownValue", side, Self.sides.joined(separator: ", ")) }
            edit = .hinge(index: position, side: side)
        case "set_height":
            edit = .height(index: position, height: input.integer("height"))
        case "set_depth":
            edit = .depth(index: position, depth: input.integer("depth"))
        case "reset_cabinet":
            edit = .reset(position)
        default:
            return .failure("assistant.draws.unknownAction", action)
        }
        guard let after = await draws.apply(edit) else { return .failure("assistant.draws.none") }
        return ToolResult(lines: [.make("assistant.draws.changed", before.shorthand, after.shorthand)] + DrawsLines.describe(after))
    }
}
