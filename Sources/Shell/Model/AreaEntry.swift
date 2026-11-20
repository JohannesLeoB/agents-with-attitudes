import Design
import Foundation

public struct AreaEntry: Sendable, Decodable, Equatable {
    public let id: String
    public let titleKey: String
    public let lanes: AreaLanes
    public let kind: String?
    public let title: String?

    public init(id: String, titleKey: String, lanes: AreaLanes, kind: String? = nil, title: String? = nil) {
        self.id = id
        self.titleKey = titleKey
        self.lanes = lanes
        self.kind = kind
        self.title = title
    }

    public func label(_ localize: (String) -> String) -> String {
        title ?? localize(titleKey)
    }

    func titled(_ next: String) -> AreaEntry {
        AreaEntry(id: id, titleKey: titleKey, lanes: lanes, kind: kind, title: next)
    }
}
