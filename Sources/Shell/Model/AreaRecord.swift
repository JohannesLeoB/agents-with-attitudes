import Foundation

public struct AreaRecord: Codable, Identifiable, Equatable, Sendable {
    public let id: String
    public let kind: String
    public var title: String
    public var mark: String
    public let created: Date

    public init(id: String, kind: String, title: String, mark: String, created: Date) {
        self.id = id
        self.kind = kind
        self.title = title
        self.mark = mark
        self.created = created
    }

    public static func make(kind: String, title: String, existing: [AreaRecord]) -> AreaRecord {
        let taken = Set(existing.map(\.id))
        var id = kind + "-" + suffix()
        while taken.contains(id) { id = kind + "-" + suffix() }
        let created = Date(timeIntervalSince1970: Date().timeIntervalSince1970.rounded(.down))
        return AreaRecord(id: id, kind: kind, title: title, mark: mark(of: title), created: created)
    }

    public static func mark(of title: String) -> String {
        let words = title.split(whereSeparator: { $0 == " " || $0 == "-" }).prefix(2)
        let letters = words.compactMap(\.first).map(String.init).joined().uppercased()
        return letters.isEmpty ? "?" : letters
    }

    private static func suffix() -> String {
        String(UUID().uuidString.prefix(8)).lowercased()
    }
}
