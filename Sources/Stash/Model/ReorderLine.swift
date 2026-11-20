import Foundation

public struct ReorderLine: Equatable {
    public enum Reason: String, Equatable {
        case belowMinimum, project, both

        public var key: String { "stash.reorder.reason." + rawValue }
    }

    public let position: Int
    public let name: String
    public let unit: String
    public let quantity: Int
    public let minimum: Int
    public let target: Int
    public let suggested: Int
    public let projectShortage: Int
    public let reason: Reason
    public let manufacturer: String
    public let ean: String
    public let link: String
}
