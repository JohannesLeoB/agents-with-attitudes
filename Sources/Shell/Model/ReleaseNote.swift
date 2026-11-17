import Foundation

public struct ReleaseNote: Decodable, Equatable, Identifiable, Sendable {
    public let build: Int
    public let date: String
    public let items: [ReleaseItem]

    public var id: Int { build }

    public var day: Date? {
        try? Date(date, strategy: Date.ISO8601FormatStyle().year().month().day())
    }
}

public struct ReleaseItem: Decodable, Equatable, Hashable, Sendable {
    public let title: String
    public let text: String
    public let place: String

    enum CodingKeys: String, CodingKey {
        case title
        case text
        case place = "where"
    }
}
