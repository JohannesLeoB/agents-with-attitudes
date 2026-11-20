import Foundation

public struct SyncSnapshot: Codable, Equatable, Sendable {
    public struct Place: Codable, Equatable, Sendable {
        public let space: String
        public let table: String
    }

    public struct Before: Codable, Equatable, Sendable {
        public let pos: Int
        public let values: [String: String]
        public let extra: [String: String]
        public let origin: String
        public let sourceKey: String
        public let status: String
        public let imageFile: String
        public let extraImages: String
        public let quantity: Int
        public let minQuantity: Int
        public var targetQuantity: Int?
        public var customRank: Int?
    }

    public struct Attached: Codable, Equatable, Sendable {
        public let pos: Int
        public let file: String
    }

    public let at: Date
    public let link: Place
    public var created: [Int]
    public let before: [Before]
    public var summary: SyncSummary
    public var after: [Before]
    public var attached: [Attached]
}

public struct SyncUndo: Equatable, Sendable {
    public let kept: [Int]
    public let stillListed: Bool
}

public struct SyncApplied: Equatable, Sendable {
    public let file: URL?
    public let summary: SyncSummary
    public let at: Date
}
