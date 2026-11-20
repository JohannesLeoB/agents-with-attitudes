import Foundation

public protocol Item: Identifiable, Sendable where ID == String {
    var connector: Connector.ID { get }
}
