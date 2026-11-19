import Foundation
import Hub

public struct FoundMessage: Identifiable, Sendable {
    public let connector: Connector.ID
    public let summary: MessageSummary

    public var id: String { connector + "/" + summary.id }
}
