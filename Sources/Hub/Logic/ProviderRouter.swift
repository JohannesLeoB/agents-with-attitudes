
struct ProviderRouter: Sendable {
    private let providers: [String: any ConnectorProviderPort]

    init(_ providers: [any ConnectorProviderPort]) {
        var table: [String: any ConnectorProviderPort] = [:]
        for provider in providers { table[provider.id] = provider }
        self.providers = table
    }

    func provider(_ id: String) -> (any ConnectorProviderPort)? { providers[id] }

    func classify(_ error: any Error, provider id: String?) -> Classification {
        guard let id, let provider = providers[id] else { return Classification.generic(error) }
        return provider.classify(error)
    }
}
