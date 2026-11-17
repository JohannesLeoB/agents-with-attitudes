import Core
import Foundation

public struct StashDataset: Codable, Identifiable, Equatable, Sendable {
    public let id: String
    public var name: String
    public var mark: String
    public let store: String
    public var link: DatasetLink?
    public var packs: [String]
    public var folder: DatasetFolder?

    public init(id: String, name: String, mark: String, store: String, link: DatasetLink? = nil, packs: [String] = [],
                folder: DatasetFolder? = nil) {
        self.id = id
        self.name = name
        self.mark = mark
        self.store = store
        self.link = link
        self.packs = packs
        self.folder = folder
    }

    enum CodingKeys: String, CodingKey {
        case id, name, mark, store, link, packs, folder
    }

    public init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        id = try fields.decode(String.self, forKey: .id)
        name = try fields.decode(String.self, forKey: .name)
        mark = try fields.decode(String.self, forKey: .mark)
        store = try fields.decode(String.self, forKey: .store)
        link = try fields.decodeIfPresent(DatasetLink.self, forKey: .link)
        packs = (try? fields.decodeIfPresent([String].self, forKey: .packs)) ?? []
        folder = try? fields.decodeIfPresent(DatasetFolder.self, forKey: .folder)
    }

    public func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(id, forKey: .id)
        try fields.encode(name, forKey: .name)
        try fields.encode(mark, forKey: .mark)
        try fields.encode(store, forKey: .store)
        try fields.encodeIfPresent(link, forKey: .link)
        if !packs.isEmpty { try fields.encode(packs, forKey: .packs) }
        try fields.encodeIfPresent(folder, forKey: .folder)
    }

    public var isFolder: Bool { folder != nil }

    public var images: String { id == Self.first.id ? "Images" : "Images-\(id)" }

    public var attachments: String { id == Self.first.id ? "Attachments" : "Attachments-\(id)" }

    public static let first = StashDataset(id: "main", name: "DIY Stash", mark: "DS", store: Core.AppIdentity.stashStore)

    static func mark(of name: String) -> String {
        let words = name.split(whereSeparator: { $0 == " " || $0 == "-" }).prefix(2)
        let letters = words.compactMap(\.first).map(String.init).joined().uppercased()
        return letters.isEmpty ? "?" : letters
    }
}
