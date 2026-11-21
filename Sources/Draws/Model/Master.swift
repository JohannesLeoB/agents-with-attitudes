import Foundation

/// A master page as in a layout program: placed text fields with placeholders, the area pictures go into,
/// and the start values a new page takes. A master can build on another one and adds its fields.
public struct Master: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public var name: String
    public var base: String?
    public var area: MasterBox?
    public var heading: String
    public var topic: String
    public var columns: Int
    public var fields: [MasterField]

    public init(id: String, name: String = "", base: String? = nil, area: MasterBox? = nil, heading: String = "", topic: String = "", columns: Int = 0,
                fields: [MasterField] = []) {
        self.id = id
        self.name = name
        self.base = base
        self.area = area
        self.heading = heading
        self.topic = topic
        self.columns = columns
        self.fields = fields
    }

    enum CodingKeys: String, CodingKey {
        case id, name, base, area, heading, topic, columns, fields
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(String.self, forKey: .id)
        name = try values.decodeIfPresent(String.self, forKey: .name) ?? id
        base = try values.decodeIfPresent(String.self, forKey: .base)
        area = try values.decodeIfPresent(MasterBox.self, forKey: .area)
        heading = try values.decodeIfPresent(String.self, forKey: .heading) ?? ""
        topic = try values.decodeIfPresent(String.self, forKey: .topic) ?? ""
        columns = max(0, try values.decodeIfPresent(Int.self, forKey: .columns) ?? 0)
        fields = try values.decodeIfPresent([MasterField].self, forKey: .fields) ?? []
    }
}

public struct MasterBox: Codable, Hashable, Sendable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }
}

public struct MasterField: Codable, Hashable, Identifiable, Sendable {
    public enum Align: String, Codable, CaseIterable, Sendable {
        case leading, center, trailing
    }

    /// Which house font the field uses: the grotesk for titles, the mono for marks, the bold mono for the signature.
    public enum Role: String, Codable, CaseIterable, Sendable {
        case title, mark, sign
    }

    public let id: String
    public var text: String
    public var x: Double
    public var y: Double
    public var width: Double
    public var align: Align
    public var role: Role
    public var size: Double
    public var upper: Bool

    public init(id: String = UUID().uuidString, text: String, x: Double, y: Double, width: Double, align: Align = .leading, role: Role = .mark,
                size: Double, upper: Bool = false) {
        self.id = id
        self.text = text
        self.x = x
        self.y = y
        self.width = width
        self.align = align
        self.role = role
        self.size = size
        self.upper = upper
    }

    enum CodingKeys: String, CodingKey {
        case id, text, x, y, width, align, role, size, upper
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        text = try values.decodeIfPresent(String.self, forKey: .text) ?? ""
        x = try values.decodeIfPresent(Double.self, forKey: .x) ?? 0
        y = try values.decodeIfPresent(Double.self, forKey: .y) ?? 0
        width = try values.decodeIfPresent(Double.self, forKey: .width) ?? 0
        align = (try? values.decodeIfPresent(Align.self, forKey: .align)) ?? .leading
        role = (try? values.decodeIfPresent(Role.self, forKey: .role)) ?? .mark
        size = try values.decodeIfPresent(Double.self, forKey: .size) ?? 0
        upper = try values.decodeIfPresent(Bool.self, forKey: .upper) ?? false
    }
}

public enum MasterText {
    /// Fills {placeholders}; empty lines drop out, and a field whose placeholders all stay empty is left out.
    public static func fill(_ text: String, _ values: [String: String]) -> String? {
        var result = ""
        var named = 0
        var filled = 0
        var rest = Substring(text)
        while let open = rest.firstIndex(of: "{"), let close = rest[open...].firstIndex(of: "}") {
            result += rest[..<open]
            let key = String(rest[rest.index(after: open)..<close])
            let value = values[key] ?? ""
            named += 1
            if !value.trimmingCharacters(in: .whitespaces).isEmpty { filled += 1 }
            result += value
            rest = rest[rest.index(after: close)...]
        }
        result += rest
        guard named == 0 || filled > 0 else { return nil }
        return result.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.joined(separator: "\n")
    }
}
