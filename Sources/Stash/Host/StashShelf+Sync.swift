import Foundation
import SwiftData

struct PreparedSync: Equatable {
    let plan: SyncPlan
    let files: [String: URL]
    let link: DatasetLink
    var fresh: Set<String> = []
}

extension StashShelf {
    public func link(of id: String) -> DatasetLink? { datasets.first { $0.id == id }?.link }

    public func plan(of id: String) -> SyncPlan? { prepared[id]?.plan }

    public func stand(of id: String) -> SyncStand {
        guard let dataset = datasets.first(where: { $0.id == id }) else { return SyncStand() }
        return SourceSyncStore.stand(in: SourceSyncStore.folder(for: dataset, in: space.root))
    }

    public func canUndo(_ id: String) -> Bool {
        guard let dataset = datasets.first(where: { $0.id == id }) else { return false }
        return !SourceSyncStore.snapshots(in: SourceSyncStore.folder(for: dataset, in: space.root)).isEmpty
    }

    public var ticking: [String] { clocks.keys.sorted() }

    public func create(from inventory: SourceInventory, table: SourceTable, mapping: SourceMapping, name: String,
                       link: DatasetLink?) -> SourceResult? {
        guard let link else { return create(from: inventory, table: table, mapping: mapping, name: name) }
        let at = Date()
        guard let dataset = create(name: name), let host = hosts[dataset.id] else { return nil }
        guard let result = read(inventory, table: table, mapping: mapping, into: host, origin: OriginStamp(src: link.source, at: at)) else {
            remove(dataset.id)
            return nil
        }
        setLink(dataset.id, link)
        SourceSyncStore.save(SyncStand(lastPull: at, cursor: nil, rows: table.rows.count),
                             in: SourceSyncStore.folder(for: dataset, in: space.root))
        status[dataset.id] = .idle(last: at)
        return result
    }

    public func setLink(_ id: String, _ link: DatasetLink?) {
        guard let index = datasets.firstIndex(where: { $0.id == id }) else { return }
        let previous = datasets[index].link
        datasets[index].link = link
        store.save(datasets)
        hosts[id]?.app.link = link
        if link == nil {
            status[id] = nil
            prepared[id] = nil
            downloaded[id] = nil
        }
        if link == nil || previous?.cadence != link?.cadence || clocks[id] == nil { startClock(id) }
    }

    public func setCadence(_ id: String, seconds: Int) {
        guard var link = link(of: id) else { return }
        link.cadence = max(0, seconds)
        setLink(id, link)
    }

    public func setAutoApply(_ id: String, _ on: Bool) {
        guard var link = link(of: id) else { return }
        link.autoApply = on
        setLink(id, link)
    }

    public func pull(_ id: String, manual: Bool = true) async {
        guard let dataset = datasets.first(where: { $0.id == id }), let link = dataset.link else { return }
        if status[id]?.isPulling == true { return }
        guard let port = port(for: link) else {
            status[id] = .failed(AppState.message(for: SourceFailure.notConnected), at: Date())
            return
        }
        let folder = SourceSyncStore.folder(for: dataset, in: space.root)
        var stand = SourceSyncStore.stand(in: folder)
        let full = manual || prepared[id] != nil || !fullPulled.contains(id) || stand.cursor == nil
        let since = full ? nil : stand.cursor?.addingTimeInterval(-60)
        let previous = status[id]
        let offline: Date? = if case .offline(let since) = previous { since } else { nil }
        status[id] = .pulling(rows: 0)
        do {
            let pulled = try await port.pull(link, since: since) { [weak self] count in
                Task { @MainActor [weak self] in
                    if self?.status[id]?.isPulling == true { self?.status[id] = .pulling(rows: count) }
                }
            }
            guard let host = try? host(for: id) else { throw SourceFailure.notFound }
            let mapping = SourceImportStore.loadProfile(dataset, root: space.root)
                ?? Self.suggest(pulled.table, in: SourceInventory(name: link.tableName, tables: [pulled.table]), packs: [])
            let items = (try? host.context.fetch(FetchDescriptor<Item>())) ?? []
            var plan = await SyncPlanEngine.plan(pulled, mapping: mapping, items: items)
            let folders = folders(for: dataset)
            var files: [String: URL] = [:]
            let pictures = plan.files.filter(\.isImage)
            let papers = plan.files.filter { !$0.isImage }
            if !pictures.isEmpty {
                let fetched = try await port.fetch(pictures, into: folders.images)
                files.merge(fetched.files) { first, _ in first }
                plan.unloaded += fetched.skipped
            }
            if !papers.isEmpty {
                let fetched = try await fetch(papers, for: id, port: port, into: folders.attachments)
                files.merge(fetched.files) { first, _ in first }
                plan.unloaded += fetched.skipped
            }
            guard !Task.isCancelled else {
                status[id] = previous
                return
            }
            if full { fullPulled.insert(id) }
            stand.lastPull = pulled.fetched
            stand.cursor = pulled.fetched
            stand.rows = pulled.complete ? pulled.table.rows.count : max(stand.rows, pulled.table.rows.count)
            SourceSyncStore.save(stand, in: folder)
            guard !plan.isEmpty else {
                prepared[id] = nil
                status[id] = .idle(last: pulled.fetched)
                return
            }
            prepared[id] = PreparedSync(plan: plan, files: files, link: link, fresh: downloaded[id] ?? [])
            status[id] = .ready(plan.summary)
            if !manual, link.autoApply, plan.isSafe { apply(id) }
        } catch {
            if Task.isCancelled || error is CancellationError {
                status[id] = previous
                return
            }
            switch error as? SourceFailure {
            case .offline: status[id] = .offline(since: offline ?? Date())
            case .rateLimited(let seconds): status[id] = .waiting(until: Date().addingTimeInterval(TimeInterval(seconds)))
            default: status[id] = .failed(AppState.message(for: error), at: Date())
            }
        }
    }

    private func fetch(_ papers: [SourceFile], for id: String, port: any DatasetSourcePort, into folder: URL) async throws -> SourceFetch {
        let absent = papers.map(\.name).filter { !FileManager.default.fileExists(atPath: folder.appendingPathComponent($0).path) }
        defer {
            let arrived = absent.filter { FileManager.default.fileExists(atPath: folder.appendingPathComponent($0).path) }
            if !arrived.isEmpty { downloaded[id, default: []].formUnion(arrived) }
        }
        return try await port.fetch(papers, into: folder)
    }

    public func recheck(_ id: String) {
        guard let ready = prepared[id], status[id]?.isPulling != true, let host = try? host(for: id) else { return }
        let fresh = SyncPlanEngine.recheck(ready.plan, items: (try? host.context.fetch(FetchDescriptor<Item>())) ?? [])
        guard !fresh.agrees(with: ready.plan) else { return }
        if fresh.isEmpty {
            prepared[id] = nil
            status[id] = .idle(last: fresh.fetched)
        } else {
            prepared[id] = PreparedSync(plan: fresh, files: ready.files, link: ready.link, fresh: ready.fresh)
            status[id] = .ready(fresh.summary)
        }
    }

    @discardableResult
    public func apply(_ id: String, choices: SyncChoices = SyncChoices()) -> Bool {
        guard status[id]?.isPulling != true, let ready = prepared[id], let dataset = datasets.first(where: { $0.id == id }),
              let host = try? host(for: id) else { return false }
        recheck(id)
        guard prepared[id]?.plan == ready.plan else { return false }
        let folders = folders(for: dataset)
        guard let receipt = SourceSyncStore.apply(ready.plan, choices: choices, link: ready.link, images: folders.images,
                                                  attachments: folders.attachments, folder: SourceSyncStore.folder(for: dataset, in: space.root),
                                                  files: ready.files, fresh: ready.fresh, context: host.context) else {
            status[id] = .failed("Abgleich fehlgeschlagen. Nichts wurde verändert.", at: Date())
            return false
        }
        SourceImportStore.saveProfile(ready.plan.mapping, dataset: dataset, root: space.root)
        host.app.profile = ready.plan.mapping
        equip(host)
        prepared[id] = nil
        downloaded[id]?.subtract(ready.fresh)
        if id == currentID, Self.active === self {
            status[id] = .idle(last: ready.plan.fetched)
            host.app.notify("Abgeglichen: " + receipt.summary.text) { [weak self] in self?.undo(id) }
        } else {
            status[id] = .applied(receipt.summary, at: receipt.at)
        }
        return true
    }

    @discardableResult
    public func undo(_ id: String) -> Bool {
        guard let dataset = datasets.first(where: { $0.id == id }), let host = try? host(for: id) else { return false }
        guard status[id]?.isPulling != true else {
            host.app.notify("Gerade läuft ein Abgleich. Rückgängig geht, sobald er fertig ist.")
            return false
        }
        guard let last = SourceSyncStore.snapshots(in: SourceSyncStore.folder(for: dataset, in: space.root)).last,
              let undone = SourceSyncStore.undo(last, attachments: folders(for: dataset).attachments, context: host.context) else { return false }
        guard !undone.outdated else {
            host.app.notify("Dieser ältere Abgleich lässt sich nicht mehr rückgängig machen.")
            return false
        }
        fullPulled.remove(id)
        if case .applied = status[id] { status[id] = .idle(last: nil) }
        switch undone.kept.count {
        case 0: host.app.notify("Abgleich rückgängig gemacht")
        case 1: host.app.notify("Abgleich rückgängig gemacht. Pos \(undone.kept[0]) wurde seither geändert und bleibt, wie sie ist.")
        default: host.app.notify("Abgleich rückgängig gemacht. \(undone.kept.count) Einträge wurden seither geändert und bleiben, wie sie sind.")
        }
        return true
    }

    public func dismiss(_ id: String) {
        if case .applied = status[id] { status[id] = .idle(last: nil) }
    }

    public func stopClocks() {
        for clock in clocks.values { clock.cancel() }
        clocks = [:]
    }

    func startClocks() {
        guard sourcePorts != nil else {
            stopClocks()
            return
        }
        for dataset in datasets { startClock(dataset.id) }
    }

    func startClock(_ id: String) {
        stopClock(id)
        guard sourcePorts != nil, let link = link(of: id), link.cadence > 0 else { return }
        let seconds = link.cadence
        clocks[id] = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(seconds))
                guard !Task.isCancelled, let self else { return }
                await self.pull(id, manual: false)
            }
        }
    }

    func stopClock(_ id: String) {
        clocks[id]?.cancel()
        clocks[id] = nil
    }

    func port(for link: DatasetLink) -> (any DatasetSourcePort)? {
        let ports = sourcePorts?() ?? []
        return ports.first { $0.kind == link.kind && $0.inlet == link.inlet } ?? ports.first { $0.kind == link.kind && link.inlet.isEmpty }
    }

    nonisolated public static func load(_ port: any DatasetSourcePort, link: DatasetLink, scratch: URL) async throws -> SourceInventory {
        let pulled = try await port.pull(link, since: nil) { _ in }
        let wanted = Set(pulled.table.hints.filter { $0.value == .image || $0.value == .datasheet }.map(\.key))
        var names = Set<String>()
        for row in pulled.table.rows {
            for column in wanted { for name in SourceImportStore.fileNames(row[column] ?? "") { names.insert(name) } }
        }
        let files = names.sorted().compactMap { pulled.files[$0] }
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        let fetched = files.isEmpty ? SourceFetch() : try await port.fetch(files, into: scratch)
        let images = files.filter(\.isImage).compactMap { fetched.files[$0.name] }
        let documents = files.filter { !$0.isImage }.compactMap { fetched.files[$0.name] }
        var inventory = SourceInventory(name: link.tableName.isEmpty ? link.kindTitle : link.tableName, tables: [pulled.table],
                                        images: images, documents: documents)
        inventory.unloaded = fetched.skipped
        return inventory
    }
}
