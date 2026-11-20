import Assistant
import Foundation

public struct TimeActivity: Hashable, Sendable, Identifiable {
    public let id: Int
    let name: String
    let isActive: Bool

    init(id: Int, name: String, isActive: Bool = true) {
        self.id = id
        self.name = name
        self.isActive = isActive
    }
}
