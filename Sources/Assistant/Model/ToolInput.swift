import Foundation

public struct ToolInput: Sendable, Equatable {
    let values: [String: String]

    init(_ values: [String: String] = [:]) {
        self.values = values
    }

    init(json: Data) {
        let object = (try? JSONDecoder().decode([String: JSONValue].self, from: json)) ?? [:]
        self.values = object.compactMapValues(\.scalarText)
    }

    func text(_ key: String) -> String {
        (values[key] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func optionalText(_ key: String) -> String? {
        let value = text(key)
        return value.isEmpty ? nil : value
    }

    func integer(_ key: String) -> Int? {
        Int(text(key))
    }

    func number(_ key: String) -> Double? {
        Double(text(key))
    }

    func flag(_ key: String) -> Bool {
        text(key).lowercased() == "true"
    }

    func date(_ key: String) -> Date? {
        Self.moment(text(key))?.date
    }

    func dateTime(_ key: String) -> (date: Date, hasTime: Bool)? {
        Self.moment(text(key))
    }

    static let dateFormats: [(pattern: String, hasTime: Bool)] = [
        ("yyyy-MM-dd HH:mm:ss", true), ("yyyy-MM-dd'T'HH:mm:ss", true),
        ("yyyy-MM-dd HH:mm", true), ("yyyy-MM-dd'T'HH:mm", true), ("yyyy-MM-dd", false),
        ("dd.MM.yyyy HH:mm", true), ("dd.MM.yyyy", false), ("dd.MM.yy", false),
    ]

    static func moment(_ raw: String) -> (date: Date, hasTime: Bool)? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.isEmpty == false else { return nil }
        if let stamped = ISO8601DateFormatter().date(from: text) { return (stamped, true) }
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = ListingEngine.timeZone
        for format in dateFormats {
            formatter.dateFormat = format.pattern
            if let date = formatter.date(from: text) { return (date, format.hasTime) }
        }
        return nil
    }
}
