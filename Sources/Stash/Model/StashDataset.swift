import Foundation

public struct StashDataset: Codable, Identifiable, Equatable, Sendable {
    public let id: String
    public var name: String
    public var mark: String
    public let store: String
    public var link: DatasetLink?

    public init(id: String, name: String, mark: String, store: String, link: DatasetLink? = nil) {
        self.id = id
        self.name = name
        self.mark = mark
        self.store = store
        self.link = link
    }

    public var images: String { id == Self.first.id ? "Images" : "Images-\(id)" }

    public var attachments: String { id == Self.first.id ? "Attachments" : "Attachments-\(id)" }

    public static let first = StashDataset(id: "main", name: "DIY Stash", mark: "DS", store: "DIYStash.store")

    static func mark(of name: String) -> String {
        let words = name.split(whereSeparator: { $0 == " " || $0 == "-" }).prefix(2)
        let letters = words.compactMap(\.first).map(String.init).joined().uppercased()
        return letters.isEmpty ? "?" : letters
    }
}
