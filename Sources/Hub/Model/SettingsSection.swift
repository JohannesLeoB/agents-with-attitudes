import Foundation

public enum SettingsSection: String, CaseIterable, Sendable, Identifiable {
    case profile
    case appearance
    case lock
    case account
    case companyData
    case drawsTemplates
    case contacts
    case newMailAccount
    case allMailboxes
    case templates
    case projectFolder
    case folderScheme
    case folderRoles
    case formStarts
    case formPhases
    case formKinds
    case formComplete
    case places
    case dataFlows
    case assistant
    case about

    public var id: String { rawValue }

    public var group: SettingsGroup {
        switch self {
        case .profile, .appearance, .lock, .account: .me
        case .companyData, .drawsTemplates: .company
        case .contacts, .newMailAccount: .connections
        case .allMailboxes, .templates: .mail
        case .projectFolder, .folderScheme, .folderRoles, .formStarts, .formPhases, .formKinds, .formComplete: .projects
        case .places, .dataFlows, .assistant, .about: .system
        }
    }

    public var key: String { "settings.section." + rawValue }

    public var detailKey: String? {
        switch self {
        case .contacts, .newMailAccount, .projectFolder, .formStarts, .formPhases, .formKinds, .formComplete: nil
        default: "settings.section." + rawValue + ".detail"
        }
    }
}
