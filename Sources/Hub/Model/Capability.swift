import Core
import Foundation

public enum Capability: String, Codable, CaseIterable, Sendable {
    case mail, calendar, contacts, files, tasks, time, documents, assistant, shipping, catalog, stock, customers

    public var key: String { "settings.socket." + rawValue }
}
