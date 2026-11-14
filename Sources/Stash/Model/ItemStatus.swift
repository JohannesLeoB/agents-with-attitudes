import Foundation

enum ItemStatus: String, CaseIterable, Identifiable {
    case draft = "entwurf"
    case active = "aktiv"
    case locked = "gesperrt"
    case archived = "archiviert"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .draft: "Entwurf"
        case .active: "Aktiv"
        case .locked: "Gesperrt"
        case .archived: "Archiviert"
        }
    }

    var symbol: String {
        switch self {
        case .draft: "pencil.line"
        case .active: "checkmark.circle"
        case .locked: "lock"
        case .archived: "archivebox"
        }
    }

    var blocksStock: Bool { self == .locked || self == .archived }
    var allowsDelete: Bool { self == .draft || self == .archived }
}
