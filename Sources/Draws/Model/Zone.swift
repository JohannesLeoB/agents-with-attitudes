import Foundation

public struct Zone: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public var name: String
    public var segments: String
    public var compartments: [[Compartment]]
    public var overrides: [CabinetOverride]

    public init(id: String = UUID().uuidString, name: String = "", segments: String = "", compartments: [[Compartment]] = [],
                overrides: [CabinetOverride] = []) {
        self.id = id
        self.name = name
        self.segments = segments
        self.compartments = compartments
        self.overrides = overrides
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        name = try values.decodeIfPresent(String.self, forKey: .name) ?? ""
        segments = try values.decodeIfPresent(String.self, forKey: .segments) ?? ""
        compartments = try values.decodeIfPresent([[Compartment]].self, forKey: .compartments) ?? []
        overrides = try values.decodeIfPresent([CabinetOverride].self, forKey: .overrides) ?? []
    }

    public var parsed: [Segment] { SegmentParser.parse(segments) }

    public func label(at index: Int) -> String { name.isEmpty ? String(index + 1) : name }

    public var total: Int { SegmentParser.total(parsed) }

    public func compartments(at index: Int) -> [Compartment] {
        compartments.indices.contains(index) ? compartments[index] : []
    }

    public func override(at index: Int) -> CabinetOverride {
        overrides.indices.contains(index) ? overrides[index] : CabinetOverride()
    }

    public mutating func retype(_ text: String) {
        let origins = SegmentParser.origins(from: segments, to: text)
        let before = self
        segments = text
        compartments = Self.trimmed(origins.map { $0.map(before.compartments(at:)) ?? [] }) { $0.isEmpty }
        overrides = Self.trimmed(origins.map { $0.map(before.override(at:)) ?? CabinetOverride() }) { $0.isEmpty }
    }

    public mutating func mark(_ field: String, _ origin: ValueOrigin, at index: Int) {
        while overrides.count <= index { overrides.append(CabinetOverride()) }
        overrides[index].origin[field] = origin
    }

    public func origin(_ field: String, at index: Int) -> ValueOrigin? {
        override(at: index).origin[field]
    }

    static func trimmed<Value>(_ values: [Value], empty: (Value) -> Bool) -> [Value] {
        var values = values
        while let last = values.last, empty(last) { values.removeLast() }
        return values
    }

    public func duplicate() -> Zone {
        Zone(name: name, segments: segments, compartments: compartments, overrides: overrides)
    }
}
