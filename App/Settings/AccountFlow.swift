import Chrome
import Core
import Design
import Hub
import Mail
import Observation
import SwiftUI

@MainActor
@Observable
final class AccountFlow {
    private(set) var step = AddStep.address
    private(set) var needsAddress = false
    enum Work {
        case connecting, checking, removing

        var key: String {
            switch self {
            case .connecting: "settings.link.connecting"
            case .checking: "settings.link.checking"
            case .removing: "settings.link.removing"
            }
        }
    }

    private(set) var work: Work?
    var busy: Bool { work != nil }
    private(set) var failure: Hint? {
        didSet {
            if let failure { Log.failure(failure.text, detail: failure.detail) }
        }
    }
    private(set) var actedOn: String?
    private(set) var checked: Connector.ID?
    var form: Socket?
    var wanted: [String: Set<Capability>] = [:]
    var values: [String: String] = [:] {
        didSet {
            if oldValue[ProviderPresets.protocolField] != values[ProviderPresets.protocolField] { applyFound() }
        }
    }

    @ObservationIgnored private let setup: any SetupPort
    @ObservationIgnored private let added: @MainActor (Connector.ID) async -> Void
    @ObservationIgnored private var running: Task<SetupFailure?, Never>?
    @ObservationIgnored private var cancelling = false
    @ObservationIgnored private let discovery: any DiscoveryPort
    @ObservationIgnored private var finding: Task<Void, Never>?
    @ObservationIgnored private var found: [[String: String]] = []
    @ObservationIgnored private var filled: [String: String] = [:]

    init(setup: any SetupPort, discovery: any DiscoveryPort = DiscoveryClient(),
         added: @escaping @MainActor (Connector.ID) async -> Void) {
        self.setup = setup
        self.discovery = discovery
        self.added = added
    }

    func discover() {
        finding?.cancel()
        let address = values[ProviderPresets.addressField] ?? ""
        finding = Task {
            let result = await DiscoveryEngine.choices(for: address, using: discovery)
            guard !Task.isCancelled, !result.isEmpty, values[ProviderPresets.addressField] == address else { return }
            found = result
            applyFound()
        }
    }

    var offersKinds: Bool { found.count > 1 }

    func proceed() {
        let address = (values[ProviderPresets.addressField] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard let domain = DiscoveryEngine.domain(of: address) else {
            needsAddress = true
            return
        }
        needsAddress = false
        failure = nil
        values[ProviderPresets.addressField] = address
        finding?.cancel()
        found = []
        if ProviderPresets.knowsServers(form?.preset?.values) {
            step = .found(domain)
            return
        }
        step = .searching
        finding = Task {
            let result = await DiscoveryEngine.choices(for: address, using: discovery)
            guard !Task.isCancelled, step == .searching, values[ProviderPresets.addressField] == address else { return }
            found = result
            applyFound()
            step = result.isEmpty ? .manual : .found(domain)
        }
    }

    func back() {
        finding?.cancel()
        failure = nil
        step = .address
    }

    private func forgetFound() {
        finding?.cancel()
        finding = nil
        found = []
        filled = [:]
    }

    private func applyFound() {
        guard let preferred = found.first else { return }
        let preset = form?.preset?.values ?? [:]
        let untouched = { (key: String) in [nil, "", preset[key], self.filled[key]].contains(self.values[key]) }
        let field = ProviderPresets.protocolField
        let choice = untouched(field) ? preferred : (found.first { $0[field] == values[field] } ?? [:])
        var next = values
        for key in ProviderPresets.incomingFields.union(choice.keys) where untouched(key) {
            next[key] = choice[key] ?? preset[key]
        }
        filled = choice
        if next != values { values = next }
    }

    func choose(_ socket: Socket, values preset: [String: String]? = nil) async {
        failure = nil
        switch socket.way {
        case .signIn:
            await add(socket, input: preset.map { .fields($0) } ?? .none)
        case .form, .key:
            forgetFound()
            form = socket
            step = preset == nil ? .address : .renewal
            values = preset ?? socket.preset?.values ?? [:]
        }
    }

    func open(_ sockets: [Socket]) {
        guard let socket = sockets.first else { return }
        failure = nil
        checked = nil
        step = .address
        needsAddress = false
        forgetFound()
        form = socket
        values = socket.preset?.values ?? [:]
    }

    func select(_ socket: Socket) {
        let previous = Set(form?.preset?.values.keys.map { $0 } ?? [])
        var kept = values.filter { !previous.contains($0.key) }
        for (key, value) in socket.preset?.values ?? [:] { kept[key] = value }
        failure = nil
        needsAddress = false
        form = socket
        values = kept
    }

    func claim(_ id: String?) {
        guard id != actedOn else { return }
        if !busy { close() }
        actedOn = id
    }

    func perform(_ step: ConnectorStep, for id: String) {
        claim(id)
        checked = nil
        switch step {
        case .add(let sockets):
            if let socket = sockets.first { Task { await choose(socket) } }
        case .renew(let connector):
            Task { await renew(connector) }
        case .none:
            failure = Hint(text: "settings.setup.unavailable", detail: ConnectorCatalogStore.standard.info(id)?.setupFile)
        }
    }

    var canCancel: Bool { running != nil }

    func cancel() {
        cancelling = true
        running?.cancel()
    }

    func renew(_ connector: Connector.ID) async {
        guard let renewal = setup.renewal(of: connector) else {
            failure = Hint(text: "settings.setup.unavailable")
            return
        }
        await choose(renewal.socket, values: renewal.values)
    }

    func add(_ socket: Socket, input: Input) async {
        guard !busy else { return }
        work = .connecting
        failure = nil
        checked = nil
        cancelling = false
        let owner = actedOn
        let task = Task { @MainActor () -> SetupFailure? in
            do throws(SetupFailure) {
                let connector = try await self.setup.add(socket, input: input)
                await self.added(connector.id)
                return nil
            } catch {
                return error
            }
        }
        running = task
        let outcome = await task.value
        running = nil
        if let outcome {
            failure = cancelling || outcome == .cancelled ? nil : outcome.hint
        } else {
            if let owner { wanted[owner] = nil }
            close()
        }
        self.work = nil
    }

    func probe(_ connector: Connector.ID) async {
        guard !busy else { return }
        work = .checking
        failure = nil
        checked = nil
        do throws(SetupFailure) {
            _ = try await setup.probe(connector)
            checked = connector
        } catch {
            failure = error.hint
        }
        work = nil
    }

    func remove(_ connectors: [Connector.ID]) async {
        guard !busy else { return }
        work = .removing
        failure = nil
        checked = nil
        for connector in connectors {
            do {
                try await setup.remove(connector)
            } catch {
                failure = Hint.failed(error)
            }
        }
        work = nil
    }

    func signOut(retiring: Bool = false) async -> Bool {
        guard !busy else { return false }
        claim(nil)
        work = .removing
        failure = nil
        let failed = retiring ? await SignOutEngine.retire(setup: setup) : await SignOutEngine.run(setup: setup)
        work = nil
        guard failed.isEmpty else {
            let names = failed.map { failure in
                let name = setup.connectors.first { $0.id == failure.connector }.map {
                    $0.account.isEmpty ? String(localized: String.LocalizationValue($0.title)) : $0.account
                } ?? failure.connector
                return name + " (" + failure.reason + ")"
            }
            failure = Hint(text: SettingsState.notDoneKey, detail: names.joined(separator: ", "))
            return false
        }
        return true
    }

    func close() {
        forgetFound()
        form = nil
        values = [:]
        failure = nil
        step = .address
        needsAddress = false
    }
}
