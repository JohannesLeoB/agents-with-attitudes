import Foundation

public struct WaitingTools: Sendable, Equatable {
    public let connector: String
    public let tools: [String]

    public init(connector: String, tools: [String]) {
        self.connector = connector
        self.tools = tools
    }
}
