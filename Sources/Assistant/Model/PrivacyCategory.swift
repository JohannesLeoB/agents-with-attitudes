import Estimate
import Foundation
import Hub

public enum PrivacyCategory: String, CaseIterable, Codable, Sendable, Equatable {
    case mail
    case calendar
    case contacts
    case drive
    case clickUp
    case notes
    case todos = "tasks"
    case catalogEstimate
    case projects = "studioKnowledge"
    case chat
    case time
    case earth

    public var key: String {
        switch self {
        case .mail: "settings.privacy.category.mail"
        case .calendar: "settings.privacy.category.calendar"
        case .contacts: "settings.privacy.category.contacts"
        case .drive: "settings.privacy.category.drive"
        case .clickUp: "settings.privacy.category.clickUp"
        case .notes: "settings.privacy.category.notes"
        case .todos: "settings.privacy.category.todos"
        case .catalogEstimate: "settings.privacy.category.catalogEstimate"
        case .projects: "settings.privacy.category.projects"
        case .chat: "settings.privacy.category.chat"
        case .time: "settings.privacy.category.time"
        case .earth: "settings.privacy.category.earth"
        }
    }
}
