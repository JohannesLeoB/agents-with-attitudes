import Foundation
import Hub

struct ConversationContext: Sendable {
    var focusedProjectID: String?
    var profile: UserProfile?
    var knowledge: ActiveKnowledge?
    var brief: AreaBrief?
    var mentions: [Mention]
    var areas: [String]
    var actorUserID: String

    init(focusedProjectID: String? = nil, profile: UserProfile? = nil,
                knowledge: ActiveKnowledge? = nil, brief: AreaBrief? = nil, mentions: [Mention] = [], areas: [String] = [],
                actorUserID: String = "assistant") {
        self.focusedProjectID = focusedProjectID
        self.profile = profile
        self.knowledge = knowledge
        self.brief = brief
        self.mentions = mentions
        self.areas = areas
        self.actorUserID = actorUserID
    }

    var scope: ToolScope {
        ToolScope(projectID: focusedProjectID)
    }
}
