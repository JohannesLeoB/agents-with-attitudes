import Foundation

public enum ProjectFailure: Error, Equatable, Sendable {
    case noRoot
    case noPattern
    case exists
    case unknownProject
    case noRoleFolder
    case noFactsFile
    case noLeadFolder
    case unwritable
    case factsUnreadable
    case unreadable

    public var key: String {
        switch self {
        case .noRoot: "projects.failure.noRoot"
        case .noPattern: "projects.failure.noPattern"
        case .exists: "projects.failure.exists"
        case .unknownProject: "projects.failure.unknownProject"
        case .noRoleFolder: "projects.failure.noRoleFolder"
        case .noFactsFile: "projects.failure.noFactsFile"
        case .noLeadFolder: "projects.failure.noLeadFolder"
        case .unwritable: "projects.failure.unwritable"
        case .factsUnreadable: "projects.failure.factsUnreadable"
        case .unreadable: "projects.failure.unreadable"
        }
    }
}
