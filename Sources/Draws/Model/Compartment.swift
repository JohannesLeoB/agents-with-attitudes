import Foundation

public enum CompartmentKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case drawer
    case open
    case shelves
    case appliance

    public var id: String { rawValue }

    public var key: String { "draws.fit." + rawValue }

    public var counted: Bool { self == .drawer || self == .shelves }
}

public struct Compartment: Codable, Hashable, Sendable {
    public var kind: CompartmentKind
    public var count: Int

    public init(kind: CompartmentKind, count: Int = 1) {
        self.kind = kind
        self.count = count
    }
}
