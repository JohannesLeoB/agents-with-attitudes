import Foundation

public enum ProjectFailure: Error, Equatable, Sendable {
    case noRoot
    case noPattern
    case exists
    case unknownProject
    case noRoleFolder
    case unwritable

    public var key: String {
        switch self {
        case .noRoot: "projects.failure.noRoot"
        case .noPattern: "projects.failure.noPattern"
        case .exists: "projects.failure.exists"
        case .unknownProject: "projects.failure.unknownProject"
        case .noRoleFolder: "projects.failure.noRoleFolder"
        case .unwritable: "projects.failure.unwritable"
        }
    }
}
