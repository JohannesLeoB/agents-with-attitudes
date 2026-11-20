import Core
import Foundation

extension ConnectorsState: SetupPort {
    var connectors: [Connector] { records }

    var sockets: [Socket] { configuration.company.sockets }

    func report(for connector: Connector.ID) -> [ReportEntry] { reports[connector] ?? [] }

    func renewals(of connector: Connector.ID) -> Int { renewCounts[connector] ?? 0 }

    func heldSlots(of connector: Connector.ID) -> Set<String> {
        Set((try? connectorStore.slots(of: connector)) ?? [])
    }

    func setValue(_ value: String?, for name: String, of connectorID: Connector.ID) throws {
        guard let connector = record(connectorID) else { return }
        let slot = KeySlot(connector: connectorID, name: name)
        var names = Set(try connectorStore.slots(of: connectorID))
        if let value {
            try configuration.keychain.put(value, at: slot)
            names.insert(name)
        } else {
            try configuration.keychain.delete(slot)
            names.remove(name)
        }
        try connectorStore.save(connector, slots: names.sorted())
        if let grant = grants[connectorID] {
            var values = grant.values
            values[name] = value
            grants[connectorID] = Grant(values: values)
        }
        renewCounts[connectorID, default: 0] += 1
        emit(.connectorChanged(connectorID))
    }

    func add(_ socket: Socket, input: Input) async throws(SetupFailure) -> Connector {
        guard let provider = router.provider(socket.provider) else {
            throw .probeFailed(Hint(text: HintEngine.unknownProviderText, detail: socket.provider))
        }
        var connector = SetupEngine.connector(id: socket.provider + "-" + UUID().uuidString, socket: socket)
        let grant: Grant
        let candidate = connector
        let values = input.values
        do {
            grant = try await Deadline.run(configuration.deadlines.signIn) {
                try await provider.signIn.signIn(candidate, input: values)
            }
        } catch is CancellationError {
            throw .cancelled
        } catch is DeadlineExpired {
            throw .probeFailed(Hint(text: HintEngine.signInTimeoutText))
        } catch {
            throw .probeFailed(HintEngine.hint(provider.classify(error)))
        }
        connector.state = .connecting
        let probing = connector
        let result: ProbeResult
        do {
            result = try await Deadline.run(configuration.deadlines.probe) { try await provider.probe.probe(probing, grant) }
        } catch is CancellationError {
            try? await provider.signIn.signOut(connector)
            throw .cancelled
        } catch is DeadlineExpired {
            try? await provider.signIn.signOut(connector)
            throw .probeFailed(Hint(text: HintEngine.timeoutText))
        } catch {
            try? await provider.signIn.signOut(connector)
            throw .probeFailed(HintEngine.hint(provider.classify(error)))
        }
        if let rejection = result.rejection {
            try? await provider.signIn.signOut(connector)
            throw .probeFailed(rejection)
        }
        if let expected = input.expectedAccount, SetupEngine.differs(expected, from: result.account) {
            try? await provider.signIn.signOut(connector)
            throw .probeFailed(Hint(text: HintEngine.accountMismatchText, detail: expected))
        }
        if let target = input.renews, var renewed = record(target), renewed.provider == socket.provider {
            let dropped = renewed.capabilities.subtracting(socket.capabilities)
            if renewed.capabilities != socket.capabilities {
                renewed.capabilities = socket.capabilities
                renewed.title = socket.title
            }
            let connector = try renew(renewed, with: grant, account: result.account)
            release(dropped, of: connector.id)
            return connector
        }
        if let existing = SetupEngine.existing(socket: socket, account: result.account, in: records) {
            if existing.provider == socket.provider, !socket.capabilities.isSubset(of: existing.capabilities) {
                var widened = existing
                widened.capabilities.formUnion(socket.capabilities)
                widened.title = socket.title
                return try renew(widened, with: grant)
            }
            guard existing.provider == socket.provider, existing.state.canRenew else {
                try? await provider.signIn.signOut(connector)
                throw .duplicate
            }
            return try renew(existing, with: grant)
        }
        var written: [KeySlot] = []
        do {
            for (name, value) in SetupEngine.sorted(grant) {
                let slot = KeySlot(connector: connector.id, name: name)
                try configuration.keychain.put(value, at: slot)
                written.append(slot)
            }
            connector.account = result.account
            connector.state = .connected(probed: configuration.clock())
            try connectorStore.save(connector, slots: SetupEngine.sorted(grant).map(\.key))
        } catch {
            for slot in written { release(slot) }
            try? await provider.signIn.signOut(connector)
            throw SetupEngine.keychainFailure(error)
        }
        grants[connector.id] = grant
        records.append(connector)
        log(connector.id, .probe, ok: true)
        emit(.connectorChanged(connector.id))
        for capability in connector.capabilities { plan(connector.id, capability) }
        return connector
    }

    func setCapabilities(_ connectorID: Connector.ID, _ capabilities: Set<Capability>) {
        guard let connector = record(connectorID), connector.capabilities != capabilities else { return }
        let dropped = connector.capabilities.subtracting(capabilities)
        let added = capabilities.subtracting(connector.capabilities)
        update(connectorID, persist: true) { $0.capabilities = capabilities }
        release(dropped, of: connectorID)
        if connector.state.isConnected {
            for capability in added { plan(connectorID, capability) }
        }
    }

    private func release(_ capabilities: Set<Capability>, of connectorID: Connector.ID) {
        for capability in capabilities {
            configuration.cadence.plan(connectorID, capability, .off)
            watchers.stop(SyncEngine.key(connectorID, capability))
            for kind in SyncEngine.kinds(of: capability) {
                delivered[kind]?[connectorID] = nil
                for feed in feeds[kind] ?? [] { feed.drop(connector: connectorID) }
            }
        }
    }

    private func release(_ slot: KeySlot) {
        do {
            try configuration.keychain.delete(slot)
        } catch {
            Log.failure("KeySlotNotReleased", detail: String(describing: error))
        }
    }

    private func restore(_ value: String, at slot: KeySlot) {
        do {
            try configuration.keychain.put(value, at: slot)
        } catch {
            Log.failure("KeySlotNotRestored", detail: String(describing: error))
        }
    }

    private func renew(_ existing: Connector, with grant: Grant, account: String? = nil) throws(SetupFailure) -> Connector {
        let previous: [String]
        do { previous = try connectorStore.slots(of: existing.id) } catch { throw SetupEngine.keychainFailure(error) }
        var saved: [String: String] = [:]
        for name in Set(previous).union(grant.values.keys) {
            if let value = (try? configuration.keychain.get(KeySlot(connector: existing.id, name: name))) ?? nil { saved[name] = value }
        }
        var written: [String] = []
        do {
            for (name, value) in SetupEngine.sorted(grant) {
                written.append(name)
                try configuration.keychain.put(value, at: KeySlot(connector: existing.id, name: name))
            }
            var connector = existing
            if let account { connector.account = account }
            connector.state = .connected(probed: configuration.clock())
            let picked = Set(previous).intersection(router.provider(existing.provider)?.pickedSlots ?? [])
            let kept = Set(grant.values.keys).union(picked)
            try connectorStore.save(connector, slots: kept.sorted())
            for name in previous where !kept.contains(name) {
                release(KeySlot(connector: existing.id, name: name))
            }
            grants[connector.id] = grant
            renewCounts[connector.id, default: 0] += 1
            if let index = records.firstIndex(where: { $0.id == connector.id }) { records[index] = connector }
            rest(connector.id, as: connector.state, persist: .never)
            for capability in connector.capabilities { plan(connector.id, capability) }
            return connector
        } catch {
            for name in written {
                let slot = KeySlot(connector: existing.id, name: name)
                if let value = saved[name] { restore(value, at: slot) } else { release(slot) }
            }
            throw SetupEngine.keychainFailure(error)
        }
    }

    func probe(_ connectorID: Connector.ID) async throws(SetupFailure) -> ProbeResult {
        guard let connector = record(connectorID), let provider = router.provider(connector.provider) else {
            throw .probeFailed(Hint(text: HintEngine.unknownConnectorText, detail: connectorID))
        }
        let stored: Grant?
        do {
            stored = try grant(for: connector)
        } catch {
            throw .probeFailed(HintEngine.hint(Classification.generic(error), fixIn: .connector(connectorID)))
        }
        guard let grant = stored else {
            rest(connectorID, as: .keychainUnreadable, persist: .never)
            throw .probeFailed(Hint(text: HintEngine.unreadableText, fixIn: .connector(connectorID)))
        }
        beginProbe(connectorID)
        defer { endProbe(connectorID) }
        do {
            let limit = configuration.deadlines.probe
            let result = try await Deadline.run(limit) { try await provider.probe.probe(connector, grant) }
            if let rejection = result.rejection {
                logFailure(connectorID, .probe, rejection)
                if rejection.kind != .transient { endProbe(connectorID, as: .failed(rejection), persist: .changed) }
                throw SetupFailure.probeFailed(rejection)
            }
            let now = configuration.clock()
            log(connectorID, .probe, ok: true)
            endProbe(connectorID, as: .connected(probed: now), persist: .always)
            for capability in connector.capabilities { plan(connectorID, capability) }
            return result
        } catch let error as SetupFailure {
            throw error
        } catch is DeadlineExpired {
            let failure = Hint(text: HintEngine.timeoutText, fixIn: .connector(connectorID), kind: .transient)
            logFailure(connectorID, .probe, failure)
            throw .probeFailed(failure)
        } catch {
            if error is CancellationError { throw .cancelled }
            let classification = classify(error, connector: connectorID)
            let failure = HintEngine.hint(classification, fixIn: .connector(connectorID))
            logFailure(connectorID, .probe, failure)
            if classification.kind != .transient { endProbe(connectorID, as: .failed(failure), persist: .changed) }
            throw .probeFailed(failure)
        }
    }

    func revoke(_ connectorID: Connector.ID) async throws {
        guard let connector = record(connectorID), let provider = router.provider(connector.provider), let grant = try? grant(for: connector) else { return }
        try await provider.signIn.revoke(grant)
    }

    func remove(_ connectorID: Connector.ID) async throws {
        guard let connector = record(connectorID) else { return }
        let names = try connectorStore.slots(of: connectorID)
        var saved: [String: String] = [:]
        for name in names {
            if let value = (try? configuration.keychain.get(KeySlot(connector: connectorID, name: name))) ?? nil {
                saved[name] = value
            } else if let cached = grants[connectorID]?.values[name] {
                saved[name] = cached
            }
        }
        func restore(_ done: [String]) {
            for name in done {
                if let value = saved[name] { self.restore(value, at: KeySlot(connector: connectorID, name: name)) }
            }
        }
        var attempted: [String] = []
        for name in names {
            attempted.append(name)
            do {
                try configuration.keychain.delete(KeySlot(connector: connectorID, name: name))
            } catch {
                restore(attempted)
                throw error
            }
        }
        do {
            try connectorStore.delete(connectorID)
        } catch {
            restore(attempted)
            throw error
        }
        grants[connectorID] = nil
        forget(connectorID)
        reports[connectorID] = nil
        for kind in delivered.keys { delivered[kind]?[connectorID] = nil }
        records.removeAll { $0.id == connectorID }
        for capability in connector.capabilities {
            configuration.cadence.plan(connectorID, capability, .off)
            watchers.stop(SyncEngine.key(connectorID, capability))
        }
        if let provider = router.provider(connector.provider) { try? await provider.signIn.signOut(connector) }
        for prefix in [Self.cadencePrefix, Self.lastSyncPrefix] {
            do {
                try settingStore.remove(withPrefix: prefix + connectorID + "|")
            } catch {
                Log.failure("RemoveSettingsLeft", detail: String(describing: error))
            }
        }
        cadences = cadences.filter { !$0.key.hasPrefix(connectorID + "|") }
        syncedAt = syncedAt.filter { !$0.key.hasPrefix(connectorID + "|") }
        for list in feeds.values { list.forEach { $0.drop(connector: connectorID) } }
        emit(.connectorRemoved(connectorID))
    }
}
