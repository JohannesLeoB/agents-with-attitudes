import Core
import Foundation

public enum HubFailure: Error, Equatable, Sendable {
    case provider(Hint)
    case notConnected(Connector.ID)
    case capabilityMissing(Connector.ID, Capability)
}
