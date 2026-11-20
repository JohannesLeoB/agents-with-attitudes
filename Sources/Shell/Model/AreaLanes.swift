import Design
import Foundation

public struct AreaLanes: Sendable, Decodable, Equatable {
    public let leadingKey: String?
    public let trailingKey: String?

    public init(leadingKey: String? = nil, trailingKey: String? = nil) {
        self.leadingKey = leadingKey
        self.trailingKey = trailingKey
    }
}
