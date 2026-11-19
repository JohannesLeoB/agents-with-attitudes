import Foundation

public enum ProjectContribution: Identifiable, Sendable, Equatable {
    case folder(FolderContribution)

    public var connector: String {
        switch self {
        case .folder(let folder): folder.connector
        }
    }

    public var id: String { connector }
}
