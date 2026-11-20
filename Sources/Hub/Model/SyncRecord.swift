import Foundation

public protocol SyncRecord: Identifiable, Sendable where ID == String {
    var connector: Connector.ID { get }
}
