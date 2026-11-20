import Foundation

public struct UpdateNoteTool: ToolPort {
    private let notes: any NotesPort

    public init(notes: any NotesPort) {
        self.notes = notes
    }

    public static let toolName = "update_note"

    public var name: String { Self.toolName }
    public var access: ToolAccess { .write }
    public var privacy: PrivacyCategory { .notes }
    public var kit: ToolKit { .notes }
    public var manifestID: String { "ASSISTANT_NOTES" }
    public var activityKey: String { "assistant.activity.notes" }
    public var parameters: [ToolParameter] { [ToolParameter("note", required: true), ToolParameter("text", required: true)] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let query = input.text("note")
        let text = input.text("text")
        guard query.isEmpty == false, text.isEmpty == false else { return .failure("assistant.notes.needBoth") }
        do {
            guard let note = try await notes.update(matching: query, newBody: text, scopedTo: scope.projectID) else {
                return .failure("assistant.notes.notFound", query)
            }
            return ToolResult(.make("assistant.notes.updated", note.ref, note.body))
        } catch let ambiguity as MatchAmbiguity {
            return ambiguity.failure(query)
        } catch {
            return .failure("assistant.notes.updateFailed", error.localizedDescription)
        }
    }
}
