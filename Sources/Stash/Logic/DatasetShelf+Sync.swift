import Chrome
import Core
import Foundation
import SwiftData

public struct PreparedSync: Equatable {
    public let plan: SyncPlan
    public let files: [String: URL]
    public let link: DatasetLink
}

extension DatasetShelf {
    public func link(of id: String) -> DatasetLink? { datasets.first { $0.id == id }?.link }

    public func plan(of id: String) -> SyncPlan? { prepared[id]?.plan }

    public func checkpoint(of id: String) -> SyncCheckpoint {
        guard let dataset = datasets.first(where: { $0.id == id }) else { return SyncCheckpoint() }
        return SourceSyncStore.checkpoint(in: SourceSyncStore.folder(for: dataset, in: space.root))
    }

    public func canUndo(_ id: String) -> Bool {
        guard let dataset = datasets.first(where: { $0.id == id }) else { return false }
        return !SourceSyncStore.snapshots(in: SourceSyncStore.folder(for: dataset, in: space.root)).isEmpty
    }

    public func create(from inventory: SourceInventory, table: SourceTable, mapping: SourceMapping, name: String,
                       link: DatasetLink?) throws -> SourceResult? {
        guard let link else { return try create(from: inventory, table: table, mapping: mapping, name: name) }
        let at = Date()
        let dataset = try create(name: name)
        guard let host = hosts[dataset.id] else { return nil }
        guard let result = read(inventory, table: table, mapping: mapping, into: host, origin: OriginStamp(src: link.source, at: at)) else {
            try remove(dataset.id)
            return nil
        }
        do {
            try setLink(dataset.id, link)
            try SourceSyncStore.save(SyncCheckpoint(lastPull: at, cursor: nil, rows: table.rows.count),
                                     in: SourceSyncStore.folder(for: dataset, in: space.root))
        } catch {
            try? remove(dataset.id)
            throw error
        }
        status[dataset.id] = .idle(last: at)
        return result
    }

    public func setLink(_ id: String, _ link: DatasetLink) throws {
        guard let index = datasets.firstIndex(where: { $0.id == id }) else { return }
        let previous = datasets[index].link
        var next = datasets
        next[index].link = link
        try keep(next)
        hosts[id]?.app.link = link
        if previous?.cadence != link.cadence { startClock(id) }
    }

    public func unlink(_ id: String) throws {
        guard let index = datasets.firstIndex(where: { $0.id == id }), datasets[index].link != nil else { return }
        var next = datasets
        next[index].link = nil
        try keep(next)
        hosts[id]?.app.link = nil
        clock.stop(id)
        prepared[id] = nil
        status[id] = nil
    }

    public func setCadence(_ id: String, _ cadence: Cadence) throws {
        guard var link = link(of: id) else { return }
        link.cadence = cadence
        try setLink(id, link)
    }

    public func setAutoApply(_ id: String, _ on: Bool) throws {
        guard var link = link(of: id) else { return }
        link.autoApply = on
        try setLink(id, link)
    }

    public func pull(_ id: String, manual: Bool = true) async {
        if isMirrored(id) {
            pullFolder(id, manual: manual)
            return
        }
        guard let dataset = datasets.first(where: { $0.id == id }), let link = dataset.link, clock.begin(id) else { return }
        defer { clock.end(id) }
        let start = ContinuousClock.now
        guard let port = port(for: link) else {
            status[id] = .failed(.notConnected, at: Date())
            if manual { record(id, .pull, connector: link.kind, start: start, error: protocolTexts.string(SourceFailure.notConnected.key)) }
            return
        }
        let folder = SourceSyncStore.folder(for: dataset, in: space.root)
        var checkpoint = SourceSyncStore.checkpoint(in: folder)
        let full = manual || prepared[id] != nil || !fullPulled.contains(id) || checkpoint.cursor == nil
        let since = full ? nil : checkpoint.cursor?.addingTimeInterval(-60)
        let previous = status[id]
        let offline: Date? = if case .offline(let since) = previous { since } else { nil }
        let recovering = previous?.failing == true
        status[id] = .pulling(rows: 0)
        do {
            let pulled = try await port.pull(link, since: since) { [weak self] count in
                Task { @MainActor [weak self] in
                    if self?.status[id]?.isPulling == true { self?.status[id] = .pulling(rows: count) }
                }
            }
            guard let host = try? host(for: id) else { throw SourceFailure.notFound }
            guard let mapping = try SourceImportStore.loadProfile(dataset, root: space.root) else { throw SourceFailure.notFound }
            let items = try host.context.fetch(FetchDescriptor<Item>())
            let fingerprint = full && pulled.complete ? Self.fingerprint(pulled.table) : nil
            if !manual, let fingerprint, fingerprint == checkpoint.fingerprint, prepared[id] == nil {
                checkpoint.lastPull = pulled.fetched
                checkpoint.cursor = pulled.fetched
                try SourceSyncStore.save(checkpoint, in: folder)
                fullPulled.insert(id)
                status[id] = .idle(last: pulled.fetched)
                if recovering { record(id, .pull, connector: link.kind, start: start, read: pulled.table.rows.count) }
                return
            }
            var plan = await SyncPlanEngine.plan(pulled, mapping: mapping, items: items)
            let folders = folders(for: dataset)
            var files: [String: URL] = [:]
            for (wanted, target) in [(plan.files.filter(\.isImage), folders.images), (plan.files.filter { !$0.isImage }, folders.attachments)]
                where !wanted.isEmpty {
                let fetched = try await port.fetch(wanted, into: target)
                files.merge(fetched.files) { first, _ in first }
                plan.unloaded += fetched.skipped
            }
            if full { fullPulled.insert(id) }
            checkpoint.lastPull = pulled.fetched
            checkpoint.cursor = pulled.fetched
            checkpoint.rows = pulled.complete ? pulled.table.rows.count : max(checkpoint.rows, pulled.table.rows.count)
            if let fingerprint { checkpoint.fingerprint = fingerprint }
            try SourceSyncStore.save(checkpoint, in: folder)
            if manual || recovering || !pulled.table.rows.isEmpty {
                record(id, .pull, connector: link.kind, start: start, read: pulled.table.rows.count, written: 0)
            }
            guard !plan.isEmpty else {
                prepared[id] = nil
                status[id] = .idle(last: pulled.fetched)
                return
            }
            prepared[id] = PreparedSync(plan: plan, files: files, link: link)
            status[id] = .ready(plan.summary)
            if !manual, link.autoApply, plan.isSafe, plan.automatic { apply(id) }
        } catch {
            if Task.isCancelled || error is CancellationError {
                status[id] = previous
                return
            }
            let failure = error as? SourceFailure ?? .unreadable(error.localizedDescription)
            record(id, .pull, connector: link.kind, start: start, error: protocolTexts.format(failure.key, arguments: failure.arguments))
            switch error as? SourceFailure {
            case .offline: status[id] = .offline(since: offline ?? Date())
            case .rateLimited(let seconds): status[id] = .waiting(until: Date().addingTimeInterval(TimeInterval(seconds)))
            case let failure?: status[id] = .failed(failure, at: Date())
            case nil: status[id] = .failed(.unreadable(error.localizedDescription), at: Date())
            }
        }
    }

    public func check(_ id: String) async -> SourceFailure? {
        guard let link = link(of: id) else { return .notConnected }
        guard status[id]?.isPulling != true else { return nil }
        let failure: SourceFailure?
        if let folder = sourceFolder(of: id) {
            var directory: ObjCBool = false
            failure = FileManager.default.fileExists(atPath: folder.path, isDirectory: &directory) && directory.boolValue ? nil : .notFound
        } else if let port = port(for: link) {
            do {
                let sheets = try await port.sheets(in: link.space)
                failure = sheets.contains { $0.id == link.table } ? nil : .notFound
            } catch {
                failure = error as? SourceFailure ?? .unreadable(error.localizedDescription)
            }
        } else {
            failure = .notConnected
        }
        switch failure {
        case .offline?:
            status[id] = .offline(since: Date())
        case .rateLimited(let seconds)?:
            status[id] = .waiting(until: Date().addingTimeInterval(TimeInterval(seconds)))
        case let failure?:
            status[id] = .failed(failure, at: Date())
        case nil:
            if status[id]?.failing == true { status[id] = .idle(last: checkpoint(of: id).lastPull) }
        }
        return failure
    }

    public func recheck(_ id: String) {
        guard let ready = prepared[id], let host = try? host(for: id) else { return }
        let items: [Item]
        do {
            items = try host.context.fetch(FetchDescriptor<Item>())
        } catch {
            prepared[id] = nil
            status[id] = .failed(.unreadable(error.localizedDescription), at: Date())
            record(id, .apply, connector: ready.link.kind, start: .now, error: protocolTexts.format(SourceFailure.unreadable("").key,
                                                                                                   arguments: [error.localizedDescription]))
            return
        }
        let fresh = SyncPlanEngine.recheck(ready.plan, items: items)
        guard !fresh.agrees(with: ready.plan) else { return }
        if fresh.isEmpty {
            prepared[id] = nil
            status[id] = .idle(last: fresh.fetched)
        } else {
            prepared[id] = PreparedSync(plan: fresh, files: ready.files, link: ready.link)
            status[id] = .ready(fresh.summary)
        }
    }

    @discardableResult
    public func apply(_ id: String, choices: SyncChoices = SyncChoices()) -> Bool {
        guard let ready = prepared[id], let dataset = datasets.first(where: { $0.id == id }) else {
            current.app.notify(Phrase("stash.syncSheet.changed"), failed: true)
            return false
        }
        guard let host = try? host(for: id) else {
            status[id] = .failed(.notFound, at: Date())
            return false
        }
        recheck(id)
        guard prepared[id]?.plan == ready.plan else {
            host.app.notify(Phrase("stash.syncSheet.changed"), failed: true)
            return false
        }
        let start = ContinuousClock.now
        let folders = folders(for: dataset)
        guard let applied = SourceSyncStore.apply(ready.plan, choices: choices, link: ready.link, images: folders.images,
                                                  attachments: folders.attachments, folder: SourceSyncStore.folder(for: dataset, in: space.root),
                                                  files: ready.files, context: host.context) else {
            status[id] = .failed(.unapplied, at: Date())
            record(id, .apply, connector: ready.link.kind, start: start, error: protocolTexts.string(SourceFailure.unapplied.key))
            return false
        }
        let summary = applied.summary
        record(id, .apply, connector: ready.link.kind, start: start, read: ready.plan.incoming.count,
               written: summary.added + summary.changed + summary.conflicts + summary.gone + summary.back)
        prepared[id] = nil
        do {
            try SourceImportStore.saveProfile(ready.plan.mapping, dataset: dataset, root: space.root)
            host.app.profile = ready.plan.mapping
            equip(host)
        } catch {
            let failure = SourceFailure.unsaved(error.localizedDescription)
            record(id, .apply, connector: ready.link.kind, start: start, error: protocolTexts.format(failure.key, arguments: failure.arguments))
            status[id] = .failed(failure, at: Date())
            return true
        }
        if id == currentID, Self.active === self {
            status[id] = .idle(last: ready.plan.fetched)
            if let file = applied.file {
                host.app.notify(.joined([Phrase("stash.sync.done"), applied.summary.phrase], separator: " ")) { [weak self] in self?.undo(id, snapshot: file) }
            } else {
                host.app.notify(.joined([Phrase("stash.sync.done"), applied.summary.phrase, Phrase("stash.sync.undoUnsaved")], separator: " "))
            }
        } else {
            status[id] = .applied(applied.summary, at: applied.at)
        }
        return true
    }

    @discardableResult
    public func undo(_ id: String, snapshot: URL? = nil) -> Bool {
        guard let dataset = datasets.first(where: { $0.id == id }), let host = try? host(for: id),
              let last = snapshot ?? SourceSyncStore.snapshots(in: SourceSyncStore.folder(for: dataset, in: space.root)).last,
              let undone = SourceSyncStore.undo(last, context: host.context) else { return false }
        record(id, .undo, connector: dataset.link?.kind ?? FolderSourceStore.kind, start: ContinuousClock.now)
        fullPulled.remove(id)
        if case .applied = status[id] { status[id] = .idle(last: nil) }
        let done = switch undone.kept.count {
        case 0: Phrase("stash.sync.undone")
        case 1: Phrase("stash.sync.undone.kept.one", String(undone.kept[0]))
        default: Phrase("stash.sync.undone.kept", count: undone.kept.count)
        }
        host.app.notify(undone.stillListed ? .joined([done, Phrase("stash.sync.undoStale")], separator: " ") : done)
        return true
    }

    public func dismiss(_ id: String) {
        if case .applied = status[id] { status[id] = .idle(last: nil) }
    }

    public func stopClocks() {
        clock.stopAll()
    }

    public func startClocks() {
        for dataset in datasets { startClock(dataset.id) }
    }

    public func startClock(_ id: String) {
        clock.plan(id, link(of: id)?.cadence ?? .off) { [weak self] in
            await self?.pull(id, manual: false)
        }
    }

    nonisolated static func fingerprint(_ table: SourceTable) -> String {
        let rows = table.rows.enumerated().map { index, row in
            let key = index < table.keys.count ? table.keys[index] : ""
            return key + "\u{1E}" + row.keys.sorted().map { $0 + "=" + (row[$0] ?? "") }.joined(separator: "\u{1F}")
        }
        return Fingerprint.of(table.columns + rows.sorted())
    }

    public func port(for link: DatasetLink) -> (any DatasetConnectorPort)? {
        sourcePorts?().first { $0.kind == link.kind && $0.connector == link.connector }
    }

    nonisolated public static func load(_ port: any DatasetConnectorPort, link: DatasetLink, scratch: URL,
                                        progress: @escaping @Sendable (SourceLoading) -> Void) async throws -> SourceInventory {
        let pulled = try await port.pull(link, since: nil) { progress(.rows($0)) }
        let wanted = Set(pulled.table.hints.filter { $0.value == .image || $0.value == .datasheet }.map(\.key))
        var names = Set<String>()
        for row in pulled.table.rows {
            for column in wanted { for name in SourceImportStore.fileNames(row[column] ?? "") { names.insert(name) } }
        }
        let files = names.sorted().compactMap { pulled.files[$0] }
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        if !files.isEmpty { progress(.files(files.count)) }
        let fetched = files.isEmpty ? SourceFetch() : try await port.fetch(files, into: scratch)
        let images = files.filter(\.isImage).compactMap { fetched.files[$0.name] }
        let documents = files.filter { !$0.isImage }.compactMap { fetched.files[$0.name] }
        var inventory = SourceInventory(name: link.tableName.isEmpty ? link.kindName : link.tableName, tables: [pulled.table],
                                        images: images, documents: documents)
        inventory.unloaded = fetched.skipped
        return inventory
    }
}
