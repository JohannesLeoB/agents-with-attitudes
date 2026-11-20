import Core
import Foundation

public enum ConnectorEvent: Equatable, Sendable {
    case connectorChanged(Connector.ID)
    case connectorRemoved(Connector.ID)
    case syncFinished(Capability, Connector.ID)
    case syncFailed(Capability, Connector.ID, Hint)
    case itemsArrived(DataKind)
}
