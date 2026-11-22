import Foundation
import Storage

@MainActor
public protocol ToolAuditPort: AnyObject {
    func log(connectorID: String, actorUserID: String, action: ConnectorLogAction, errorMessage: String?, summary: String)
}
