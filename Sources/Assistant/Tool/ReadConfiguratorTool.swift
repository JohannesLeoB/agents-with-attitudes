import Foundation

public struct ReadConfiguratorTool: ToolPort {
    private let draws: any DrawsPort

    public init(draws: any DrawsPort) {
        self.draws = draws
    }

    public var name: String { "read_configurator" }
    public var access: ToolAccess { .read }
    public var privacy: PrivacyCategory { .projects }
    public var kit: ToolKit { .draws }
    public var parameters: [ToolParameter] { [] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        guard let view = await draws.view() else { return .failure("assistant.draws.none") }
        return ToolResult(lines: DrawsLines.describe(view))
    }
}

enum DrawsLines {
    static let dash = "\u{2013}"

    static func describe(_ view: DrawsView) -> [Phrase] {
        let segments = view.segments.enumerated()
            .map { String($0.offset + 1) + ": " + String($0.element.width) + ($0.element.code.isEmpty ? "" : " " + $0.element.code) }
            .joined(separator: "; ")
        var lines: [Phrase] = [
            .make("assistant.draws.zone", view.zone, view.zones.joined(separator: ", "), view.shorthand, String(view.total),
                  segments.isEmpty ? dash : segments, String(view.selected + 1)),
        ]
        let cabinets = view.segments.enumerated().map { index, segment in
            let size = [segment.height, segment.depth].map { $0.map(String.init) ?? dash }
            var parts = [segment.type, String(segment.width) + " × " + size[0] + " × " + size[1] + " mm"]
            if !segment.split.isEmpty { parts.append("split " + segment.split) }
            if !segment.hinge.isEmpty { parts.append("hinge " + segment.hinge) }
            if !segment.fronts.isEmpty { parts.append("fronts " + segment.fronts.joined(separator: " / ")) }
            return String(index + 1) + ": " + parts.joined(separator: ", ")
        }
        if !cabinets.isEmpty {
            lines.append(.make("assistant.draws.cabinets", cabinets.joined(separator: "; ")))
        }
        if !view.types.isEmpty {
            let types = view.types.map { $0.type + " = " + $0.name + " (" + $0.size + ")" }
            lines.append(.make("assistant.draws.types", types.joined(separator: ", "), view.splits.joined(separator: ", "),
                               view.heights.isEmpty ? dash : view.heights))
        }
        if !view.unsettled.isEmpty {
            let values = view.unsettled.map { $0.path + " = " + $0.value + " (" + $0.status + ($0.source.isEmpty ? "" : ", " + $0.source) + ")" }
            lines.append(.make("assistant.draws.unsettled", values.joined(separator: "; ")))
        }
        if !view.materials.isEmpty {
            let chosen = view.materials.map { $0.part + " = " + ($0.option.isEmpty ? DrawsMaterialInfo.none : $0.option) }
            let options = view.options.map { $0.id + " = " + $0.name }
            lines.append(.make("assistant.draws.materials", chosen.joined(separator: ", "), options.isEmpty ? dash : options.joined(separator: ", ")))
        }
        if view.library.isEmpty {
            lines.append(.make("assistant.draws.library.empty"))
        } else {
            let entries = view.library.map { $0.code + " = " + $0.name + " (" + $0.kind + ", " + $0.size + ", " + $0.library + ")" }
            lines.append(.make("assistant.draws.library", entries.joined(separator: "; ")))
        }
        return lines
    }
}
