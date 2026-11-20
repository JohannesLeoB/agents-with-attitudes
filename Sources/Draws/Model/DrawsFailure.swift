import Project

public enum DrawsFailure: Equatable, Sendable {
    case folder(ProjectFailure)
    case variantUnwritable
    case plan(String)

    public var key: String {
        switch self {
        case .folder(let failure): failure.key
        case .variantUnwritable: "draws.failure.unwritable"
        case .plan(let key): key
        }
    }
}
