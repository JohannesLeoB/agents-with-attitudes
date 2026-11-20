import Foundation

public struct ItemGroup: Equatable {
    public let title: String
    public let keyed: Bool
    public let positions: [Int]

    public static let noneKey = "stash.group.none"

    public var key: String? { title.isEmpty ? Self.noneKey : keyed ? title : nil }
}
