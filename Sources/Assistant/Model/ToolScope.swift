import Estimate
import Foundation
import Hub

public struct ToolScope: Sendable, Equatable {
    var projectID: String?
    var driveFolderID: String?
    var taskListID: String?
    var conversation: UUID?
    var earth: Bool

    init(projectID: String? = nil, driveFolderID: String? = nil, taskListID: String? = nil, conversation: UUID? = nil, earth: Bool = false) {
        self.projectID = Self.clean(projectID)
        self.driveFolderID = Self.clean(driveFolderID)
        self.taskListID = Self.clean(taskListID)
        self.conversation = conversation
        self.earth = earth
    }

    private static func clean(_ value: String?) -> String? {
        let trimmed = (value ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
