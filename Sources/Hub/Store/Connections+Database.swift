import Storage

extension Connections {
    @MainActor
    public static func make(_ configuration: Configuration, database: SQLiteStore) throws -> Connections {
        var company = configuration.company
        let known = Set(company.sockets.map(\.id))
        company.sockets += configuration.providers.flatMap { $0.sockets(personal: .person(configuration.person.id)) }
            .filter { !known.contains($0.id) }
        var resolved = configuration
        resolved.company = company
        let state = try ConnectorsState(resolved, connectors: ConnectorStore(database: database), settings: SettingStore(database: database),
                                    watchers: FolderChanges(firstPause: configuration.deadlines.watchPause))
        let setup = PresetSetup(wrapped: state, rules: state, cadences: configuration.cadences)
        return Connections(access: state, setup: setup, rules: state)
    }
}
