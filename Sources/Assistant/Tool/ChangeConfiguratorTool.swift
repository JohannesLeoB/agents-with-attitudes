import Foundation

public struct ChangeConfiguratorTool: ToolPort {
    private let draws: any DrawsPort

    public init(draws: any DrawsPort) {
        self.draws = draws
    }

    public static let toolName = "change_configurator"

    public var name: String { Self.toolName }
    public var access: ToolAccess { .write }
    public var privacy: PrivacyCategory { .projects }
    public var kit: ToolKit { .draws }
    public var parameters: [ToolParameter] {
        [ToolParameter("action", required: true), ToolParameter("segments"), ToolParameter("position", kind: .integer),
         ToolParameter("width", kind: .integer), ToolParameter("code"), ToolParameter("target", kind: .integer),
         ToolParameter("zone", kind: .integer), ToolParameter("type"), ToolParameter("split"), ToolParameter("hinge"),
         ToolParameter("height", kind: .integer), ToolParameter("depth", kind: .integer), ToolParameter("part"), ToolParameter("option")]
    }

    public func promptKeys(available: Set<String>) -> [String] { [promptKey, "assistant.tool.change_configurator.designer"] }

    static let hinges = ["left", "right"]

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        guard let before = await draws.view() else { return .failure("assistant.draws.none") }
        let action = input.text("action").lowercased()
        let position = input.integer("position").map { $0 - 1 } ?? before.selected
        let edit: DrawsEdit
        switch action {
        case "set_segments":
            guard let text = input.optionalText("segments") else { return .failure("assistant.draws.missing", "segments") }
            edit = .shorthand(text)
        case "place_cabinet":
            let code = input.text("code").lowercased()
            if !code.isEmpty, !before.library.contains(where: { $0.code == code }) {
                return .failure("assistant.draws.unknownValue", code, before.library.map(\.code).joined(separator: ", "))
            }
            guard !code.isEmpty || input.integer("width") != nil else { return .failure("assistant.draws.missing", "code") }
            edit = .place(code: code, width: input.integer("width"), at: input.integer("position").map { $0 - 1 } ?? before.segments.count)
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
        case "set_cabinet":
            var change = DrawsCabinetChange(height: input.integer("height"), depth: input.integer("depth"))
            if let type = input.optionalText("type")?.lowercased() {
                guard let known = before.types.first(where: { $0.type.lowercased() == type }) else {
                    return .failure("assistant.draws.unknownValue", type, before.types.map(\.type).joined(separator: ", "))
                }
                change.type = known.type
            }
            if let split = input.optionalText("split")?.lowercased() {
                guard before.splits.contains(split) else { return .failure("assistant.draws.unknownValue", split, before.splits.joined(separator: ", ")) }
                change.split = split
            }
            if let hinge = input.optionalText("hinge")?.lowercased() {
                guard Self.hinges.contains(hinge) else { return .failure("assistant.draws.unknownValue", hinge, Self.hinges.joined(separator: ", ")) }
                change.hinge = hinge
            }
            guard !change.isEmpty else { return .failure("assistant.draws.missing", "type, split, hinge, height, depth") }
            edit = .cabinet(index: position, change: change)
        case "reset_cabinet":
            edit = .reset(position)
        case "set_material":
            guard let part = input.optionalText("part")?.lowercased() else { return .failure("assistant.draws.missing", "part") }
            guard before.materials.contains(where: { $0.part == part }) else {
                return .failure("assistant.draws.unknownValue", part, before.materials.map(\.part).joined(separator: ", "))
            }
            guard let option = input.optionalText("option") else { return .failure("assistant.draws.missing", "option") }
            let allowed = before.options.map(\.id) + [DrawsMaterialInfo.none] + (part == DrawsMaterialInfo.plinth ? [DrawsMaterialInfo.followFront] : [])
            let named = before.options.first { $0.name.lowercased() == option.lowercased() }?.id
            guard let known = named ?? allowed.first(where: { $0.lowercased() == option.lowercased() }) else {
                return .failure("assistant.draws.unknownValue", option, allowed.joined(separator: ", "))
            }
            edit = .material(part: part, option: known)
        default:
            return .failure("assistant.draws.unknownAction", action)
        }
        guard let after = await draws.apply(edit) else { return .failure("assistant.draws.none") }
        return ToolResult(lines: [.make("assistant.draws.changed", before.shorthand, after.shorthand)] + DrawsLines.describe(after))
    }
}
