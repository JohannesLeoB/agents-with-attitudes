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
        if view.library.isEmpty {
            lines.append(.make("assistant.draws.library.empty"))
        } else {
            let entries = view.library.map { $0.code + " = " + $0.name + " (" + $0.kind + ", " + $0.size + ", " + $0.library + ")" }
            lines.append(.make("assistant.draws.library", entries.joined(separator: "; ")))
        }
        return lines
    }
}
