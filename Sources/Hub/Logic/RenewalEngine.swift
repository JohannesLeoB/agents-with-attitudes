
enum RenewalEngine {
    static func renewal(of id: Connector.ID, connectors: [Connector], sockets: [Socket]) -> Renewal? {
        guard let connector = connectors.first(where: { $0.id == id }) else { return nil }
        let matching = sockets.filter { $0.provider == connector.provider }
        guard var socket = matching.first(where: { $0.title == connector.title && connector.capabilities.isSubset(of: $0.capabilities) })
            ?? matching.first(where: { connector.capabilities.isSubset(of: $0.capabilities) }) ?? matching.first else { return nil }
        if !connector.capabilities.isEmpty, connector.capabilities.isSubset(of: socket.capabilities) { socket.capabilities = connector.capabilities }
        var values = socket.preset?.values ?? [:]
        if case .form(let fields) = socket.way {
            for field in fields where field.holdsAccount { values[field.id] = connector.account }
        }
        if connector.capabilities.contains(.mail), !connector.account.isEmpty { values[Input.expectedAccountKey] = connector.account }
        values[Input.renewsKey] = connector.id
        return Renewal(socket: socket, values: values)
    }
}
