import Estimate
import Foundation
import Hub

struct ConversationContext: Sendable {
    var focusedProjectID: String?
    var focusedDriveFolderID: String?
    var focusedTaskListID: String?
    var projects: [ProjectEntry]
    var profile: UserProfile?
    var knowledge: ActiveKnowledge?
    var brief: AreaBrief?
    var mentions: [Mention]
    var areas: [String]
    var actorUserID: String

    init(focusedProjectID: String? = nil, focusedDriveFolderID: String? = nil, focusedTaskListID: String? = nil,
                projects: [ProjectEntry] = [], profile: UserProfile? = nil,
                knowledge: ActiveKnowledge? = nil, brief: AreaBrief? = nil, mentions: [Mention] = [], areas: [String] = [],
                actorUserID: String = "assistant") {
        self.focusedProjectID = focusedProjectID
        self.focusedDriveFolderID = focusedDriveFolderID
        self.focusedTaskListID = focusedTaskListID
        self.projects = projects
        self.profile = profile
        self.knowledge = knowledge
        self.brief = brief
        self.mentions = mentions
        self.areas = areas
        self.actorUserID = actorUserID
    }

    var scope: ToolScope {
        ToolScope(projectID: focusedProjectID, driveFolderID: focusedDriveFolderID, taskListID: focusedTaskListID)
    }
}
