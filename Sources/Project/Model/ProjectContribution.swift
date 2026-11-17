import Foundation

public enum ProjectContribution: Identifiable, Sendable, Equatable {
    case folder(FolderContribution)

    public var inlet: String {
        switch self {
        case .folder(let folder): folder.inlet
        }
    }

    public var id: String { inlet }
}
