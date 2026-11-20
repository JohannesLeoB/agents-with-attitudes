import Foundation

public enum ConversationScope: Codable, Sendable, Equatable, Hashable {
    case home
    case thread(UUID)

    var rawKey: String {
        switch self {
        case .home: "home"
        case .thread(let id): "thread:\(id.uuidString)"
        }
    }

    var thread: UUID? {
        if case .thread(let id) = self { id } else { nil }
    }
}
