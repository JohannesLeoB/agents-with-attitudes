import Estimate
import Foundation
import Hub

public enum ConversationScope: Codable, Sendable, Equatable, Hashable {
    case home
    case project(String)
    case thread(UUID)

    var rawKey: String {
        switch self {
        case .home: "home"
        case .project(let number): "project:\(number)"
        case .thread(let id): "thread:\(id.uuidString)"
        }
    }

    var thread: UUID? {
        if case .thread(let id) = self { id } else { nil }
    }

    init?(rawKey: String) {
        if rawKey == "home" {
            self = .home
        } else if rawKey.hasPrefix("project:") {
            self = .project(String(rawKey.dropFirst("project:".count)))
        } else if rawKey.hasPrefix("thread:"), let id = UUID(uuidString: String(rawKey.dropFirst("thread:".count))) {
            self = .thread(id)
        } else {
            return nil
        }
    }
}
