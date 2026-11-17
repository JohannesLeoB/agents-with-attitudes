import Foundation

public enum ItemStatus: String, CaseIterable, Identifiable {
    case draft = "entwurf"
    case active = "aktiv"
    case locked = "gesperrt"
    case archived = "archiviert"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .draft: "Entwurf"
        case .active: "Aktiv"
        case .locked: "Gesperrt"
        case .archived: "Archiviert"
        }
    }

    public var symbol: String {
        switch self {
        case .draft: "pencil.line"
        case .active: "checkmark.circle"
        case .locked: "lock"
        case .archived: "archivebox"
        }
    }

    public var blocksStock: Bool { self == .locked || self == .archived }
    public var allowsDelete: Bool { self == .draft || self == .archived }
}
