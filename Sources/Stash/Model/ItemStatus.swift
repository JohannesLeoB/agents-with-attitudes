import Foundation

public enum ItemStatus: String, CaseIterable, Identifiable, Sendable {
    case draft
    case active
    case locked
    case archived

    static let stored: [String: ItemStatus] = ["entwurf": .draft, "aktiv": .active, "gesperrt": .locked, "archiviert": .archived]

    public init?(stored value: String) {
        guard let status = ItemStatus(rawValue: value) ?? Self.stored[value] else { return nil }
        self = status
    }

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
