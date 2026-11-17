import Foundation
import SwiftData

struct PreparedSync: Equatable {
    let plan: SyncPlan
    let files: [String: URL]
    let link: DatasetLink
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
        datasets[index].link = link
        store.save(datasets)
        hosts[id]?.app.link = link
        if link == nil {
            status[id] = nil
            prepared[id] = nil
        }
        startClock(id)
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
        let full = manual || !fullPulled.contains(id) || stand.cursor == nil
        let since = full ? nil : stand.cursor?.addingTimeInterval(-60)
        let offline: Date? = if case .offline(let since) = status[id] { since } else { nil }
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
            let plan = await SyncPlanEngine.plan(pulled, mapping: mapping, items: items)
            let folders = folders(for: dataset)
            var files: [String: URL] = [:]
            let pictures = plan.files.filter(\.isImage)
            let papers = plan.files.filter { !$0.isImage }
            if !pictures.isEmpty { files.merge(try await port.fetch(pictures, into: folders.images)) { first, _ in first } }
            if !papers.isEmpty { files.merge(try await port.fetch(papers, into: folders.attachments)) { first, _ in first } }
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
            prepared[id] = PreparedSync(plan: plan, files: files, link: link)
            status[id] = .ready(plan.summary)
            if !manual, link.autoApply, plan.isSafe { apply(id) }
        } catch let failure as SourceFailure {
            switch failure {
            case .offline: status[id] = .offline(since: offline ?? Date())
            case .rateLimited(let seconds): status[id] = .waiting(until: Date().addingTimeInterval(TimeInterval(seconds)))
            default: status[id] = .failed(AppState.message(for: failure), at: Date())
            }
        } catch {
            status[id] = .failed(AppState.message(for: error), at: Date())
        }
    }

    @discardableResult
    public func apply(_ id: String, choices: SyncChoices = SyncChoices()) -> Bool {
        guard let ready = prepared[id], let dataset = datasets.first(where: { $0.id == id }), let host = try? host(for: id) else { return false }
        let folders = folders(for: dataset)
        guard let receipt = SourceSyncStore.apply(ready.plan, choices: choices, link: ready.link, images: folders.images,
                                                  attachments: folders.attachments, folder: SourceSyncStore.folder(for: dataset, in: space.root),
                                                  files: ready.files, context: host.context) else {
            status[id] = .failed("Abgleich fehlgeschlagen. Nichts wurde verändert.", at: Date())
            return false
        }
        SourceImportStore.saveProfile(ready.plan.mapping, dataset: dataset, root: space.root)
        host.app.profile = ready.plan.mapping
        equip(host)
        prepared[id] = nil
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
        guard let dataset = datasets.first(where: { $0.id == id }), let host = try? host(for: id),
              let last = SourceSyncStore.snapshots(in: SourceSyncStore.folder(for: dataset, in: space.root)).last,
              SourceSyncStore.undo(last, context: host.context) else { return false }
        if case .applied = status[id] { status[id] = .idle(last: nil) }
        host.app.notify("Abgleich rückgängig gemacht")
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
        let fetched = files.isEmpty ? [:] : try await port.fetch(files, into: scratch)
        let images = files.filter(\.isImage).compactMap { fetched[$0.name] }
        let documents = files.filter { !$0.isImage }.compactMap { fetched[$0.name] }
        return SourceInventory(name: link.tableName.isEmpty ? link.kindTitle : link.tableName, tables: [pulled.table],
                               images: images, documents: documents)
    }
}
