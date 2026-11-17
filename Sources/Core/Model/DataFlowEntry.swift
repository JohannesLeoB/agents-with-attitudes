import Foundation

public struct DataFlowEntry: Codable, Identifiable, Equatable, Sendable {
    public let id: String
    public let at: Date
    public let connector: String
    public let action: String
    public let thing: String
    public let name: String
    public var read: Int
    public var written: Int
    public var error: String?
    public var millis: Int
    public var shadow: [DataFlowShadow]?
    public var undoes: String?

    public init(id: String = UUID().uuidString, at: Date = Date(), connector: String, action: String, thing: String, name: String,
                read: Int = 0, written: Int = 0, error: String? = nil, millis: Int = 0, shadow: [DataFlowShadow]? = nil,
                undoes: String? = nil) {
        self.id = id
        self.at = at
        self.connector = connector
        self.action = action
        self.thing = thing
        self.name = name
        self.read = read
        self.written = written
        self.error = error
        self.millis = millis
        self.shadow = shadow
        self.undoes = undoes
    }

    public enum CodingKeys: String, CodingKey {
        case id, connector, action, thing, name, read, written, error, shadow, undoes
        case at = "time"
        case millis = "duration_ms"
    }

    public var failed: Bool { error != nil }

    public var undoable: Bool { !(shadow ?? []).isEmpty && error == nil }

    public static func millis(since start: ContinuousClock.Instant) -> Int {
        let elapsed = ContinuousClock.now - start
        return Int(elapsed.components.seconds * 1000 + elapsed.components.attoseconds / 1_000_000_000_000_000)
    }
}

public struct DataFlowShadow: Codable, Equatable, Sendable {
    public let table: String
    public let key: String
    public let before: [String: String]?
    public let after: [String: String]?

    public init(table: String, key: String, before: [String: String]?, after: [String: String]?) {
        self.table = table
        self.key = key
        self.before = before
        self.after = after
    }
}
