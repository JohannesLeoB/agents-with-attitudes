import Core
import Foundation

public struct KeySlot: Hashable, Sendable {
    var connector: Connector.ID
    var name: String

    public init(connector: Connector.ID, name: String) {
        self.connector = connector
        self.name = name
    }
}
