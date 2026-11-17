import Foundation

public struct MediaFile: Identifiable, Equatable, Sendable {
    public let id: String
    public var url: URL
    public var name: String
    public var folder: String
    public var kind: MediaKind
    public var size: Int?
    public var created: Date?
    public var modified: Date?
    public var cloud: Bool
    public var identity: UInt64?
    public var facts: MediaFacts?

    public init(id: String, url: URL, name: String, folder: String, kind: MediaKind, size: Int? = nil, created: Date? = nil,
                modified: Date? = nil, cloud: Bool = false, identity: UInt64? = nil, facts: MediaFacts? = nil) {
        self.id = id
        self.url = url
        self.name = name
        self.folder = folder
        self.kind = kind
        self.size = size
        self.created = created
        self.modified = modified
        self.cloud = cloud
        self.identity = identity
        self.facts = facts
    }

    public func sameContent(as other: MediaFile) -> Bool {
        size == other.size && modified == other.modified && cloud == other.cloud
    }

    public var stamp: String { id + "|" + String(modified?.timeIntervalSinceReferenceDate ?? 0) + "|" + String(cloud) }

    public var factsDue: Bool { facts == nil && !cloud && kind != .document && kind != .other }
}
