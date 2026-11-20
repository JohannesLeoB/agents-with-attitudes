import Foundation

public struct LogFrictionPointTool: ToolPort {
    private let journal: any JournalPort

    public init(journal: any JournalPort) {
        self.journal = journal
    }

    public static let toolName = "log_friction_point"

    public var name: String { Self.toolName }
    public var access: ToolAccess { .write }
    public var privacy: PrivacyCategory { .chat }
    public var kit: ToolKit { .notes }
    public var parameters: [ToolParameter] { [ToolParameter("kind", required: true), ToolParameter("text", required: true)] }

    static func kind(from raw: String?) -> JournalEntry.Kind {
        switch raw?.lowercased() {
        case "cannot_read": .cannotRead
        case "contradiction": .contradiction
        case "missing_info": .missingInfo
        default: .other
        }
    }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let text = input.text("text")
        guard text.isEmpty == false else { return .failure("assistant.journal.noText") }
        do {
            try await journal.append(JournalEntry(projectID: scope.projectID, kind: Self.kind(from: input.optionalText("kind")), text: text))
            return ToolResult(.make("assistant.journal.logged"))
        } catch {
            return .failure("assistant.journal.failed", error.localizedDescription)
        }
    }
}
