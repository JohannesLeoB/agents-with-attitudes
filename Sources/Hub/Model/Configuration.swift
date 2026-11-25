import Core
import Foundation

public struct Configuration {
    var person: Person
    var company: CompanySetup
    var providers: [any ConnectorProviderPort]
    var keychain: any KeychainPort
    var cadence: any CadencePort
    var cost: any CostPort
    var catalog: PortRegistry
    var clock: @Sendable () -> Date
    var deadlines: Deadlines
    var reportLimit: Int
    var cadences: [Capability: Cadence]
    /// A connector write that failed, with what was written and why.
    var writeFailed: @MainActor @Sendable (String, any Error) -> Void

    public init(person: Person, company: CompanySetup, providers: [any ConnectorProviderPort], keychain: any KeychainPort,
                cadence: any CadencePort, cost: any CostPort, catalog: PortRegistry = PortRegistry(),
                clock: @escaping @Sendable () -> Date = { Date() }, deadlines: Deadlines = .standard,
                reportLimit: Int = 100, cadences: [Capability: Cadence] = [:],
                writeFailed: @escaping @MainActor @Sendable (String, any Error) -> Void = { _, _ in }) {
        self.person = person
        self.company = company
        self.providers = providers
        self.keychain = keychain
        self.cadence = cadence
        self.cost = cost
        self.catalog = catalog
        self.clock = clock
        self.deadlines = deadlines
        self.reportLimit = max(1, reportLimit)
        self.cadences = cadences
        self.writeFailed = writeFailed
    }
}

public struct Deadlines: Equatable, Sendable {
    var signIn: Duration
    var probe: Duration
    var watchPause: Duration
    var pushFallback: Duration

    init(signIn: Duration = .seconds(300), probe: Duration = .seconds(60), watchPause: Duration = .seconds(2),
         pushFallback: Duration = .seconds(300)) {
        self.signIn = signIn
        self.probe = probe
        self.watchPause = watchPause
        self.pushFallback = pushFallback
    }

    public static let standard = Deadlines()
}

public struct CompanySetup: Sendable {
    var sockets: [Socket]

    public init(sockets: [Socket] = []) {
        self.sockets = sockets
    }
}
