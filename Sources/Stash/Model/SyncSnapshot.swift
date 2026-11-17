import Foundation

struct SyncSnapshot: Codable, Equatable, Sendable {
    struct Place: Codable, Equatable, Sendable {
        let space: String
        let table: String
    }

    struct Before: Codable, Equatable, Sendable {
        let pos: Int
        let values: [String: String]
        let extra: [String: String]
        let origin: String
        let sourceKey: String
        let status: String
        let imageFile: String
        let extraImages: String
        let quantity: Int
        let minQuantity: Int
        var targetQuantity: Int?
        var customRank: Int?
    }

    struct Attached: Codable, Equatable, Sendable {
        let pos: Int
        let file: String
        let fresh: Bool
    }

    let at: Date
    let link: Place
    var created: [Int]
    let before: [Before]
    var summary: SyncSummary
    var after: [Before]?
    var attached: [Attached]?
}

public struct SyncUndo: Equatable, Sendable {
    public let kept: [Int]
    public var outdated = false
}

public struct SyncReceipt: Equatable, Sendable {
    public let file: URL
    public let summary: SyncSummary
    public let at: Date
}
