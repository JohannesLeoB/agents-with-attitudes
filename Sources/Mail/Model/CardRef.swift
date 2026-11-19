import Foundation
import Hub
import Shell

public enum CardRef: Hashable, Sendable {
    case message(String)
    case draft(UUID)

    public var id: String {
        switch self {
        case .message(let id): id
        case .draft(let id): id.uuidString
        }
    }
}

public struct Overview: Equatable, Sendable {
    public var open = false
    public var hot: CardRef?
}

struct ParkedMailbox {
    var stack: [CardRef] = []
    var front: CardRef?
    var message: String?
}
