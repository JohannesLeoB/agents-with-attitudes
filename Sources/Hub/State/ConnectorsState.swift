import Core
import Foundation
import Observation

@MainActor @Observable
final class ConnectorsState: RulesPort {
    static let cadencePrefix = "cadence|"
    static let lastSyncPrefix = "lastsync|"

    var records: [Connector] = []
    var queue: [SyncJob] = []
    var reports: [Connector.ID: [ReportEntry]] = [:]
    var syncedAt: [String: Date] = [:]
    var progresses: [String: RunProgress] = [:]

    @ObservationIgnored let configuration: Configuration
    @ObservationIgnored let connectorStore: any ConnectorPort
    @ObservationIgnored let settingStore: any SettingPort
    @ObservationIgnored let router: ProviderRouter
    @ObservationIgnored let watchers: any FolderWatchPort
    @ObservationIgnored var grants: [Connector.ID: Grant] = [:]
    @ObservationIgnored var renewCounts: [Connector.ID: Int] = [:]
    @ObservationIgnored var running: Set<String> = []
    @ObservationIgnored var tracking: [String: Int] = [:]
    @ObservationIgnored var resting: [Connector.ID: ConnectorState] = [:]
    @ObservationIgnored var probes: Set<Connector.ID> = []
    @ObservationIgnored var feeds: [DataKind: [any StockFeedPort]] = [:]
    @ObservationIgnored var stocks: [String: AnyObject] = [:]
    @ObservationIgnored var delivered: [DataKind: [Connector.ID: (records: [any SyncRecord], at: Date)]] = [:]
    @ObservationIgnored let broadcast = Broadcast<ConnectorEvent>()
    @ObservationIgnored var cadences: [String: Cadence] = [:]

    init(_ configuration: Configuration, connectors: any ConnectorPort, settings: any SettingPort, watchers: any FolderWatchPort) throws {
        self.configuration = configuration
        connectorStore = connectors
        settingStore = settings
        let router = ProviderRouter(configuration.providers)
        self.router = router
        self.watchers = watchers
        records = try connectors.load().map { connector in
            guard connector.capabilities.isEmpty, let provider = router.provider(connector.provider) else { return connector }
            var filled = connector
            filled.capabilities = provider.capabilities
            return filled
        }
        reports = try connectors.loadReports()
        try loadSettings()
        configuration.cadence.attach { [weak self] connector, capability in
            guard let self else { return SyncReport(connector: connector, capability: capability, result: .skipped) }
            return await self.runSync(connector, capability)
        }
        for connector in records where connector.state.isConnected {
            for capability in connector.capabilities { plan(connector.id, capability) }
        }
    }

    func record(_ id: Connector.ID) -> Connector? {
        records.first { $0.id == id }
    }

    func plan(_ connector: Connector.ID, _ capability: Capability) {
        let value = cadence(connector, capability)
        configuration.cadence.plan(connector, capability, value)
        watch(connector, capability, value)
        switch value {
        case .every, .push:
            let port = configuration.cadence
            Task { await port.trigger(connector, capability) }
        case .off, .manual:
            break
        }
    }

    func watch(_ connectorID: Connector.ID, _ capability: Capability, _ value: Cadence) {
        let key = SyncEngine.key(connectorID, capability)
        watchers.stop(key)
        switch value {
        case .every, .push: break
        case .off, .manual: return
        }
        guard let connector = record(connectorID), connector.state.isConnected, connector.capabilities.contains(capability) else { return }
        guard let provider = router.provider(connector.provider), let grant = try? grant(for: connector),
              let port = try? provider.adapter(ChangePort.self, for: connector, grant, renewal: renewal(connectorID)) else {
            poll(connectorID, capability)
            return
        }
        let cadence = configuration.cadence
        watchers.start(key, port: port, isTransient: { provider.classify($0).kind == .transient },
                       fire: { await cadence.trigger(connectorID, capability) },
                       unavailable: { [weak self] in
                           Task { @MainActor in self?.poll(connectorID, capability) }
                       })
    }

    func poll(_ connectorID: Connector.ID, _ capability: Capability) {
        guard cadence(connectorID, capability) == .push else { return }
        configuration.cadence.plan(connectorID, capability, .every(configuration.deadlines.pushFallback))
    }

    func loadSettings() throws {
        for (key, data) in try settingStore.all() {
            let parts = key.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
            guard parts.count == 3 else { continue }
            let pair = parts[1] + "|" + parts[2]
            switch parts[0] + "|" {
            case Self.cadencePrefix:
                guard let value = SettingEngine.decoded(data, as: Cadence.self) else { continue }
                if value == .off {
                    cadences[pair] = .manual
                    persist(Self.cadencePrefix + pair, Cadence.manual)
                } else {
                    cadences[pair] = value
                }
            case Self.lastSyncPrefix:
                if let value = SettingEngine.decoded(data, as: Date.self) { syncedAt[pair] = value }
            default:
                break
            }
        }
    }

    func persist<V: Encodable>(_ key: String, _ value: V) {
        do { try settingStore.store(value, forKey: key) } catch { configuration.writeFailed() }
    }

    func emit(_ event: ConnectorEvent) {
        broadcast.emit(event)
    }

    func update(_ id: Connector.ID, persist: Bool, _ change: (inout Connector) -> Void) {
        guard let index = records.firstIndex(where: { $0.id == id }) else { return }
        change(&records[index])
        if persist {
            do { try connectorStore.save(records[index]) } catch { configuration.writeFailed() }
        }
        emit(.connectorChanged(id))
    }

    func log(_ connector: Connector.ID, _ event: ReportEvent, capability: Capability? = nil, ok: Bool) {
        if ReportEngine.repeatsSuccess(ok: ok, event: event, capability: capability, in: reports[connector] ?? []) { return }
        store(ReportEngine.entry(connector: connector, event: event, capability: capability, ok: ok, at: configuration.clock()))
    }

    func logFailure(_ connector: Connector.ID, _ event: ReportEvent, capability: Capability? = nil, _ hint: Hint) {
        store(ReportEngine.failureEntry(connector: connector, event: event, capability: capability, hint: hint, at: configuration.clock()))
    }

    private func store(_ entry: ReportEntry) {
        do { try connectorStore.append(entry, limit: configuration.reportLimit) } catch { configuration.writeFailed() }
        reports[entry.connector] = ReportEngine.appended(entry, to: reports[entry.connector] ?? [], limit: configuration.reportLimit)
    }

    func grant(for connector: Connector) throws -> Grant? {
        if let cached = grants[connector.id] { return cached }
        let names: [String]
        do {
            names = try connectorStore.slots(of: connector.id)
        } catch {
            Log.failure("KeySlotsUnread", detail: String(describing: error))
            throw error
        }
        guard !names.isEmpty else { return nil }
        var values: [String: String] = [:]
        for name in names {
            do {
                guard let value = try configuration.keychain.get(KeySlot(connector: connector.id, name: name)) else { return nil }
                values[name] = value
            } catch {
                Log.failure("KeySlotUnreadable", detail: String(describing: error))
                return nil
            }
        }
        let loaded = Grant(values: values)
        grants[connector.id] = loaded
        return loaded
    }

    func meter(_ connector: Connector.ID, _ capability: Capability) -> CostMeter {
        CostMeter(connector: connector, capability: capability, cost: configuration.cost, clock: configuration.clock)
    }

    func cadence(_ connector: Connector.ID, _ capability: Capability) -> Cadence {
        cadences[SyncEngine.key(connector, capability)] ?? .manual
    }

    func syncs(_ capability: Capability) -> Bool {
        configuration.catalog.syncs(capability)
    }

    func setCadence(_ connector: Connector.ID, _ capability: Capability, _ value: Cadence) {
        let key = SyncEngine.key(connector, capability)
        cadences[key] = value
        persist(Self.cadencePrefix + key, value)
        if record(connector)?.state.isConnected == true {
            configuration.cadence.plan(connector, capability, value)
        }
        watch(connector, capability, value)
    }

    func progress(_ connector: Connector.ID, _ capability: Capability) -> RunProgress? {
        progresses[SyncEngine.key(connector, capability)]
    }

    func lastSync(_ connector: Connector.ID, _ capability: Capability) -> Date? {
        syncedAt[SyncEngine.key(connector, capability)]
    }

    @discardableResult
    func syncNow(_ connector: Connector.ID, _ capability: Capability) async -> SyncReport {
        await configuration.cadence.trigger(connector, capability)
    }
}

enum Persist {
    case never
    case changed
    case always
}

extension ConnectorsState {
    func restingState(_ id: Connector.ID) -> ConnectorState? {
        if let held = resting[id] { return held }
        return record(id).map { SettingEngine.durable($0.state) }
    }

    func isWorking(_ id: Connector.ID) -> Bool {
        SyncEngine.isRunning(id, in: running) || SyncEngine.isRunning(id, in: tracking.keys)
    }

    func isBusy(_ id: Connector.ID) -> Bool {
        probes.contains(id) || isWorking(id)
    }

    func begin(_ id: Connector.ID) {
        if resting[id] == nil { resting[id] = restingState(id) }
        show(id)
    }

    func end(_ id: Connector.ID) {
        show(id)
        if !isBusy(id) { resting[id] = nil }
    }

    func rest(_ id: Connector.ID, as state: ConnectorState, persist: Persist) {
        guard record(id) != nil else { return }
        let target = state.isTransient ? SettingEngine.durable(state) : state
        let before = restingState(id)
        resting[id] = target
        if target.isStorable {
            switch persist {
            case .never: break
            case .always: save(id, target)
            case .changed: if before.map({ !$0.sameKind(as: target) }) ?? true { save(id, target) }
            }
        }
        end(id)
    }

    func probed(_ id: Connector.ID, at now: Date) {
        guard case .connected? = resting[id] else { return }
        rest(id, as: .connected(probed: now), persist: .changed)
    }

    func beginProbe(_ id: Connector.ID) {
        probes.insert(id)
        begin(id)
    }

    func endProbe(_ id: Connector.ID, as state: ConnectorState? = nil, persist: Persist = .never) {
        guard probes.remove(id) != nil else { return }
        if let state { rest(id, as: state, persist: persist) } else { end(id) }
    }

    func forget(_ id: Connector.ID) {
        resting[id] = nil
        probes.remove(id)
    }

    private func show(_ id: Connector.ID) {
        guard let base = restingState(id) else { return }
        let shown: ConnectorState
        switch base {
        case _ where probes.contains(id): shown = .connecting
        case .failed, .keychainUnreadable: shown = base
        case _ where isWorking(id): shown = .working
        default: shown = base
        }
        update(id, persist: false) { $0.state = shown }
    }

    private func save(_ id: Connector.ID, _ state: ConnectorState) {
        guard var connector = record(id) else { return }
        connector.state = state
        do { try connectorStore.save(connector) } catch { configuration.writeFailed() }
    }
}

extension ConnectorsState: AccessPort {
    var events: AsyncStream<ConnectorEvent> { broadcast.stream }

    func stock<T: SyncRecord>(_ kind: DataKind, as type: T.Type) -> StockState<T> {
        let key = kind.rawValue + "|" + String(describing: ObjectIdentifier(T.self))
        if let existing = stocks[key] as? StockState<T> { return existing }
        let made = StockState<T> { [weak self] in await self?.refresh(kind) }
        stocks[key] = made
        feeds[kind, default: []].append(made)
        for (connector, last) in delivered[kind] ?? [:] { made.apply(connector: connector, records: last.records, at: last.at) }
        return made
    }

    func refresh(_ kind: DataKind) async {
        guard let capability = kind.capability else { return }
        let targets = records.filter { $0.state.isConnected && $0.capabilities.contains(capability) }
        guard !targets.isEmpty else { return }
        let kindFeeds = feeds[kind] ?? []
        kindFeeds.forEach { $0.begin() }
        for connector in targets { _ = await runSync(connector.id, capability) }
        kindFeeds.forEach { $0.end() }
    }

    func connectors(for capability: Capability) -> [Connector] {
        records.filter { $0.state.isConnected && $0.capabilities.contains(capability) }
    }

    func configured(for capability: Capability) -> [Connector] {
        records.filter { $0.capabilities.contains(capability) }
    }

    func port<P>(_ port: P.Type, for connectorID: Connector.ID) throws(HubFailure) -> P {
        guard let connector = record(connectorID), connector.state.isConnected else { throw .notConnected(connectorID) }
        guard let spec = configuration.catalog.spec(for: port) else {
            throw .provider(Hint(text: HintEngine.unknownPortText, detail: String(describing: port)))
        }
        guard connector.capabilities.contains(spec.capability) else { throw .capabilityMissing(connectorID, spec.capability) }
        guard let provider = router.provider(connector.provider) else { throw .notConnected(connectorID) }
        let stored: Grant?
        do {
            stored = try grant(for: connector)
        } catch {
            throw .provider(HintEngine.hint(Classification.generic(error), fixIn: .connector(connectorID)))
        }
        guard let grant = stored else {
            rest(connectorID, as: .keychainUnreadable, persist: .never)
            throw .notConnected(connectorID)
        }
        do {
            guard let made = try spec.make(provider, connector, grant, meter(connectorID, spec.capability), renewal(connectorID)) as? P else {
                throw HubFailure.capabilityMissing(connectorID, spec.capability)
            }
            return made
        } catch let error as HubFailure {
            throw error
        } catch {
            throw .provider(HintEngine.hint(classify(error, connector: connectorID)))
        }
    }

    func classify(_ error: any Error, connector: Connector.ID) -> Classification {
        router.classify(error, provider: record(connector)?.provider)
    }

    func runSync(_ connectorID: Connector.ID, _ capability: Capability) async -> SyncReport {
        let key = SyncEngine.key(connectorID, capability)
        guard let connector = record(connectorID), connector.state.isConnected, connector.capabilities.contains(capability),
              !running.contains(key), let provider = router.provider(connector.provider),
              let spec = configuration.catalog.spec(for: capability), let grant = try? grant(for: connector) else {
            return SyncReport(connector: connectorID, capability: capability, result: .skipped)
        }
        running.insert(key)
        let job = SyncJob(connector: connectorID, capability: capability, startedAt: configuration.clock())
        queue.append(job)
        begin(connectorID)
        defer {
            running.remove(key)
            if tracking[key] == nil { progresses[key] = nil }
            queue.removeAll { $0 == job }
            end(connectorID)
        }
        do {
            let outcome = try await spec.run(provider, connector, grant, meter(connectorID, capability), renewal(connectorID), reporter(key))
            let now = configuration.clock()
            if record(connectorID) != nil {
                for (kind, items) in outcome.deliveries {
                    delivered[kind, default: [:]][connectorID] = (items, now)
                    for feed in feeds[kind] ?? [] { feed.apply(connector: connectorID, records: items, at: now) }
                    emit(.itemsArrived(kind))
                }
                probed(connectorID, at: now)
                syncedAt[key] = now
                persist(Self.lastSyncPrefix + key, now)
                emit(.syncFinished(capability, connectorID))
            }
            log(connectorID, .sync, capability: capability, ok: true)
            return SyncReport(connector: connectorID, capability: capability, result: .finished(items: outcome.count))
        } catch {
            if error is CancellationError {
                return SyncReport(connector: connectorID, capability: capability, result: .skipped)
            }
            let classification = classify(error, connector: connectorID)
            let failure = SyncEngine.failureHint(for: classification, connector: connectorID, current: record(connectorID)?.state)
            for kind in SyncEngine.kinds(of: capability) {
                for feed in feeds[kind] ?? [] { feed.disturb(failure) }
            }
            logFailure(connectorID, .sync, capability: capability, failure)
            switch SyncEngine.resolution(capability: capability, kind: classification.kind) {
            case .restore:
                break
            case .fail:
                rest(connectorID, as: .failed(failure), persist: .changed)
            }
            emit(.syncFailed(capability, connectorID, failure))
            return SyncReport(connector: connectorID, capability: capability, result: .failed(failure))
        }
    }

    func track<T>(_ connector: Connector.ID, _ capability: Capability, body: @MainActor (SyncReporter) async -> T) async -> T {
        let key = SyncEngine.key(connector, capability)
        tracking[key, default: 0] += 1
        begin(connector)
        defer {
            let left = (tracking[key] ?? 1) - 1
            tracking[key] = left > 0 ? left : nil
            if left <= 0, !running.contains(key) { progresses[key] = nil }
            end(connector)
        }
        return await body(reporter(key))
    }

    private func reporter(_ key: String) -> SyncReporter {
        SyncReporter { [weak self] progress in
            Task { @MainActor in
                guard let self, self.running.contains(key) || self.tracking[key] != nil else { return }
                self.progresses[key] = progress
            }
        }
    }

    func renewal(_ connectorID: Connector.ID) -> GrantRenewal {
        GrantRenewal(
            renewed: { [weak self] grant in
                Task { @MainActor in self?.adopt(grant, for: connectorID) }
            },
            failed: { [weak self] error in
                Task { @MainActor in self?.expire(connectorID, error) }
            }
        )
    }

    private func adopt(_ grant: Grant, for connectorID: Connector.ID) {
        guard let connector = record(connectorID) else { return }
        grants[connectorID] = grant
        do {
            for (name, value) in SetupEngine.sorted(grant) {
                try configuration.keychain.put(value, at: KeySlot(connector: connectorID, name: name))
            }
            try connectorStore.save(connector, slots: SetupEngine.sorted(grant).map(\.key))
            log(connectorID, .renewal, ok: true)
            emit(.connectorChanged(connectorID))
            for capability in connector.capabilities { watch(connectorID, capability, cadence(connectorID, capability)) }
        } catch {
            let failure = Hint(text: HintEngine.unwritableText, detail: String(describing: error), fixIn: .connector(connectorID))
            rest(connectorID, as: .failed(failure), persist: .changed)
        }
    }

    private func expire(_ connectorID: Connector.ID, _ error: any Error) {
        guard record(connectorID) != nil else { return }
        let failure = HintEngine.hint(Classification(kind: .signIn, original: classify(error, connector: connectorID).original),
                                      fixIn: .connector(connectorID))
        logFailure(connectorID, .renewal, failure)
        rest(connectorID, as: .failed(failure), persist: .changed)
    }
}

@MainActor @Observable
public final class StockState<T: SyncRecord>: StockFeedPort {
    public private(set) var items: [T] = []
    public private(set) var phase: StockPhase = .empty

    @ObservationIgnored private var refresher: (@MainActor () async -> Void)?
    @ObservationIgnored private var before: StockPhase?

    public init(refresher: @escaping @MainActor () async -> Void) {
        self.refresher = refresher
    }

    public func refresh() async {
        await refresher?()
    }

    func begin() {
        before = phase
        phase = .loading
    }

    func end() {
        if phase == .loading, let before { phase = before }
        before = nil
    }

    public func apply(connector: Connector.ID, records: [any SyncRecord], at: Date) {
        items = items.filter { $0.connector != connector } + records.compactMap { $0 as? T }
        phase = .current(since: at)
    }

    func drop(connector: Connector.ID) {
        items = items.filter { $0.connector != connector }
        if items.isEmpty, case .current = phase { phase = .empty }
    }

    func disturb(_ hint: Hint) {
        phase = .disturbed(hint)
    }
}

public enum StockPhase: Equatable, Sendable {
    case empty
    case loading
    case current(since: Date)
    case disturbed(Hint)
}
