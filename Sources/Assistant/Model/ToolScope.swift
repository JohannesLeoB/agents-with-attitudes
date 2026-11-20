import Foundation

public struct ToolScope: Sendable, Equatable {
    var projectID: String?
    var conversation: UUID?
    var earth: Bool

    init(projectID: String? = nil, conversation: UUID? = nil, earth: Bool = false) {
        self.projectID = Self.clean(projectID)
        self.conversation = conversation
        self.earth = earth
    }

    private static func clean(_ value: String?) -> String? {
        let trimmed = (value ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
