import Core
import Foundation

public struct Connector: Identifiable, Equatable, Codable, Sendable {
    public typealias ID = String
    public var id: ID
    public var provider: String
    public var capabilities: Set<Capability>
    var owner: Owner
    public var title: String
    public var account: String
    public var state: ConnectorState

    public init(id: ID, provider: String, capabilities: Set<Capability>, owner: Owner, title: String,
                account: String = "", state: ConnectorState = .created) {
        self.id = id
        self.provider = provider
        self.capabilities = capabilities
        self.owner = owner
        self.title = title
        self.account = account
        self.state = state
    }
}

extension CadenceChoice {
    public static func offered(for capability: Capability) -> [CadenceChoice] {
        if capability == .mail { return [.automatic, .minute1, .minutes5, .minutes15, .minutes30, .hour1, .manual] }
        return allCases.filter { $0 != .automatic && $0 != .off }
    }
}
