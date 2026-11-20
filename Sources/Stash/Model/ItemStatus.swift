import Foundation
import Shell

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

    public var key: String { "stash.status." + rawValue }

    public var icon: Icon {
        switch self {
        case .draft: .compose
        case .active: .checkCircle
        case .locked: .lock
        case .archived: .archive
        }
    }

    public var blocksStock: Bool { self == .locked || self == .archived }
    public var allowsDelete: Bool { self == .draft || self == .archived }
}
