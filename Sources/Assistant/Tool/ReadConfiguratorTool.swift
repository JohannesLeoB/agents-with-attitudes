import Foundation

public struct ReadConfiguratorTool: ToolPort {
    private let draws: any DrawsPort

    public init(draws: any DrawsPort) {
        self.draws = draws
    }

    public var name: String { "read_configurator" }
    public var access: ToolAccess { .read }
    public var privacy: PrivacyCategory { .projects }
    public var kit: ToolKit { .projects }
    public var parameters: [ToolParameter] { [] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        guard let view = await draws.view() else { return .failure("assistant.draws.none") }
        return ToolResult(lines: DrawsLines.describe(view))
    }
}

enum DrawsLines {
    static func describe(_ view: DrawsView) -> [Phrase] {
        let segments = view.segments.enumerated()
            .map { String($0.offset + 1) + ": " + String($0.element.width) + ($0.element.code.isEmpty ? "" : " " + $0.element.code) }
            .joined(separator: "; ")
        var lines: [Phrase] = [
            .make("assistant.draws.zone", view.zone, view.zones.joined(separator: ", "), view.shorthand, String(view.total),
                  segments.isEmpty ? "\u{2013}" : segments, String(view.selected + 1)),
        ]
        let cabinets = view.segments.enumerated().map { index, segment in
            let size = [segment.height, segment.depth].map { $0.map(String.init) ?? "\u{2013}" }
            var parts = [segment.type, String(segment.width) + " × " + size[0] + " × " + size[1] + " mm"]
            if !segment.division.isEmpty { parts.append("division " + segment.division) }
            if !segment.hinge.isEmpty { parts.append("hinge " + segment.hinge) }
            return String(index + 1) + ": " + parts.joined(separator: ", ")
        }
        if !cabinets.isEmpty {
            let types = view.types.keys.sorted().map { $0 + " = " + (view.types[$0] ?? "") }
            lines.append(.make("assistant.draws.cabinets", cabinets.joined(separator: "; "), types.joined(separator: ", "), view.divisions.joined(separator: ", ")))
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
