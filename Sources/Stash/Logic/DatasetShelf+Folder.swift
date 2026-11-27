import Core
import Foundation
import SwiftData

extension DatasetShelf {
    public func address(of id: String) -> String { space.id + "/" + id }

    public func isMirrored(_ id: String) -> Bool { link(of: id)?.kind == FolderSourceStore.kind }

    public func sourceFolder(of id: String) -> URL? {
        guard let link = link(of: id), link.kind == FolderSourceStore.kind else { return nil }
        return FolderSourceStore.folder(of: link)
    }

    public func needsFolder(_ id: String) -> Bool {
        guard let dataset = datasets.first(where: { $0.id == id }) else { return false }
        return dataset.link == nil && !dataset.isFolder
    }

    public func mirrorSources() {
        adoptFolders()
        for dataset in datasets where isMirrored(dataset.id) {
            watchFolder(dataset.id)
            pullFolder(dataset.id, manual: false)
        }
    }

    public func file(of id: String) -> DatasetFile? {
        guard let dataset = datasets.first(where: { $0.id == id }), let host = try? host(for: id) else { return nil }
        do {
            return try file(of: dataset, host: host)
        } catch {
            host.failSave(error, key: ModelContext.readStoppedKey)
            return nil
        }
    }

    private func file(of dataset: Dataset, host: StashHost) throws -> DatasetFile {
        DatasetFile(id: address(of: dataset.id), area: space.id, title: dataset.name, tables: try DatasetFileEngine.tables(of: host.context))
    }

    public func remirror() {
        for stream in watches.values { stream.stop() }
        watches.removeAll()
        mirrorSources()
    }

    public func adoptFolders() {
        for dataset in datasets where needsFolder(dataset.id) { migrate(dataset.id) }
    }

    @discardableResult
    public func migrate(_ id: String) -> Bool {
        guard needsFolder(id), let dataset = datasets.first(where: { $0.id == id }), let host = try? host(for: id) else { return false }
        let start = ContinuousClock.now
        let file: DatasetFile
        do { file = try self.file(of: dataset, host: host) } catch {
            fail(id, .migrate, error, start: start)
            return false
        }
        let link = FolderSourceStore.link(named: FolderSourceStore.freeName(dataset.name, id: address(of: id)))
        let folder = FolderSourceStore.folder(of: link)
        do {
            try copy(file, of: dataset, into: folder)
            let back = try FolderSourceStore.read(folder)
            let lost = missing(file, of: dataset, in: folder)
            guard back == file, lost.isEmpty, DatasetFileEngine.agrees(back) else {
                throw SourceFailure.unreadable(lost.first ?? protocolTexts.string("stash.folder.unverified"))
            }
        } catch {
            fail(id, .migrate, error, start: start, read: file.rows)
            return false
        }
        do { try setLink(id, link) } catch {
            fail(id, .migrate, error, start: start, read: file.rows)
            return false
        }
        if host.context.savePending("folder.migrate") {
            do {
                if try DatasetFileEngine.apply(file, to: host.context) > 0, !host.context.saveLogged("folder.migrate") { host.context.rollback() }
            } catch {
                host.context.rollback()
                host.failSave(error, key: ModelContext.readStoppedKey)
            }
        }
        synced[id] = file.tables
        stamp(id, folder: folder, rows: file.rows(of: .items).count)
        record(id, .migrate, start: start, read: file.rows, written: file.rows)
        watchFolder(id)
        return true
    }

    public func rebuild(_ id: String) {
        if writes[id] != nil { writeBack(id) }
        pullFolder(id, manual: true)
    }

    public func pullFolder(_ id: String, manual: Bool) {
        guard let dataset = datasets.first(where: { $0.id == id }), let folder = sourceFolder(of: id) else { return }
        let start = ContinuousClock.now
        guard let fingerprint = FolderSourceStore.fingerprint(folder) else {
            fail(id, .pull, SourceFailure.notFound, start: start)
            return
        }
        guard manual || fingerprint != checkpoint(of: id).fingerprint || status[id]?.failing == true else { return }
        do {
            var file = try FolderSourceStore.read(folder)
            let host = try host(for: id)
            guard host.context.savePending("folder.pull") else { throw SourceFailure.unapplied }
            let cache = folders(for: dataset)
            FolderSourceStore.mirror(DatasetFileEngine.pictures(in: file.rows(of: .items)),
                                     from: folder.appendingPathComponent(FolderSourceStore.pictures, isDirectory: true), to: cache.images)
            FolderSourceStore.mirror(Self.documents(file), from: folder.appendingPathComponent(FolderSourceStore.files, isDirectory: true),
                                     to: cache.attachments)
            let read = file.tables
            var kept = 0
            if !file.isLoose {
                let app = try DatasetFileEngine.tables(of: host.context)
                (file.tables, kept) = DatasetFileEngine.merge(base: synced[id] ?? app, folder: read, app: app)
            }
            let changed: Int
            do { changed = try DatasetFileEngine.apply(file, to: host.context) } catch {
                host.context.rollback()
                throw error
            }
            if changed > 0, !host.context.saveLogged("folder.pull") {
                host.context.rollback()
                throw SourceFailure.unapplied
            }
            if kept > 0 {
                let written = try self.file(of: dataset, host: host)
                try copy(written, of: dataset, into: folder)
                let shadow = DatasetFileEngine.shadow(from: read, to: written.tables)
                record(id, .write, start: start, written: shadow.count, shadow: shadow)
            }
            synced[id] = try DatasetFileEngine.tables(of: host.context)
            stamp(id, folder: folder, rows: file.rows(of: .items).count, fingerprint: kept > 0 ? nil : fingerprint)
            record(id, .pull, start: start, read: file.rows, written: changed)
            if changed > 0 { host.app.notify(Phrase("stash.folder.pulled", count: changed)) }
            let filled = DatasetFileEngine.fillIns(file)
            if filled > 0 { host.app.notify(Phrase("stash.folder.filledIn", count: filled)) }
        } catch {
            fail(id, .pull, error, start: start)
        }
    }

    public func writeBack(_ id: String) {
        writes.removeValue(forKey: id)?.cancel()
        guard let dataset = datasets.first(where: { $0.id == id }), let folder = sourceFolder(of: id), let host = hosts[id] else { return }
        let start = ContinuousClock.now
        let previous: DatasetFile?
        do { previous = try FolderSourceStore.read(folder) } catch SourceFailure.notFound { previous = nil } catch {
            fail(id, .write, error, start: start)
            return
        }
        if let current = FolderSourceStore.fingerprint(folder), current != checkpoint(of: id).fingerprint {
            pullFolder(id, manual: true)
            return
        }
        let file: DatasetFile
        do { file = try self.file(of: dataset, host: host) } catch {
            fail(id, .write, error, start: start)
            return
        }
        if let previous, !previous.isLoose, previous.tables == file.tables {
            synced[id] = file.tables
            if copyFiles(file, of: dataset, into: folder) > 0 { stamp(id, folder: folder, rows: file.rows(of: .items).count) }
            return
        }
        let shadow = DatasetFileEngine.shadow(from: previous?.tables ?? [:], to: file.tables)
        do {
            try copy(file, of: dataset, into: folder)
        } catch {
            fail(id, .write, error, start: start)
            return
        }
        synced[id] = file.tables
        stamp(id, folder: folder, rows: file.rows(of: .items).count)
        record(id, .write, start: start, written: shadow.count, shadow: shadow)
    }

    public func flushWrites() {
        var ids = Set(writes.keys)
        for (id, host) in hosts where isMirrored(id) && host.context.hasChanges && host.context.saveLogged("folder.flush") { ids.insert(id) }
        for id in ids { writeBack(id) }
    }

    @discardableResult
    public func undoWrite(_ entry: DataFlowEntry) -> Bool {
        let prefix = space.id + "/"
        guard let shadow = entry.shadow, entry.thing.hasPrefix(prefix) else { return false }
        let id = String(entry.thing.dropFirst(prefix.count))
        guard let folder = sourceFolder(of: id) else { return false }
        writeBack(id)
        let start = ContinuousClock.now
        do {
            var file = try FolderSourceStore.read(folder)
            let undone = DatasetFileEngine.undo(shadow, on: file.tables)
            let back = DatasetFileEngine.shadow(from: file.tables, to: undone.tables)
            file.tables = undone.tables
            file.format = DatasetFile.current
            try FolderSourceStore.write(file, to: folder)
            record(id, .undo, start: start, written: back.count, shadow: back, undoes: entry.id)
            pullFolder(id, manual: true)
            if undone.kept > 0 { hosts[id]?.app.notify(Phrase("stash.folder.undone.kept", count: undone.kept)) }
            return true
        } catch {
            fail(id, .undo, error, start: start)
            return false
        }
    }

    public func releaseSources() {
        for dataset in datasets { release(dataset.id, trashing: dataset.link) }
        for state in media.values { state.close() }
        media = [:]
        for host in hosts.values { DiagnosticsRelay.shared.unregister(host.context) }
    }

    func release(_ id: String, trashing link: DatasetLink?) {
        writes.removeValue(forKey: id)?.cancel()
        watches.removeValue(forKey: id)?.stop()
        if let token = saves.removeValue(forKey: id) { NotificationCenter.default.removeObserver(token) }
        guard let link, link.kind == FolderSourceStore.kind else { return }
        let folder = FolderSourceStore.folder(of: link)
        if FileManager.default.fileExists(atPath: folder.path) { try? FileManager.default.trashItem(at: folder, resultingItemURL: nil) }
    }

    func follow(_ host: StashHost) {
        let id = host.dataset.id
        let identity = ObjectIdentifier(host.context)
        if let token = saves[id] { NotificationCenter.default.removeObserver(token) }
        host.app.review = SignalEngine.review(in: host.context)
        saves[id] = NotificationCenter.default.addObserver(forName: ModelContext.didSave, object: nil, queue: .main) { [weak self, weak host] note in
            let sender = (note.object as AnyObject?).map(ObjectIdentifier.init)
            guard sender == nil || sender == identity else { return }
            MainActor.assumeIsolated {
                if let host { host.app.review = SignalEngine.review(in: host.context) }
                self?.scheduleWriteBack(id)
            }
        }
        if isMirrored(id) { synced[id] = try? DatasetFileEngine.tables(of: host.context) }
        guard isMirrored(id), checkpoint(of: id).rows > 0, (try? host.context.fetchCount(FetchDescriptor<Item>())) == 0 else { return }
        Task { @MainActor [weak self] in self?.pullFolder(id, manual: true) }
    }

    private func scheduleWriteBack(_ id: String) {
        guard isMirrored(id) else { return }
        writes[id]?.cancel()
        writes[id] = Task { @MainActor [weak self] in
            try? await Task.sleep(for: FolderSourceStore.settle)
            guard !Task.isCancelled else { return }
            self?.writeBack(id)
        }
    }

    private func watchFolder(_ id: String) {
        guard watches[id] == nil, let folder = sourceFolder(of: id) else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let stream = FolderEventStream(path: folder.path) { [weak self] _ in
            Task { @MainActor [weak self] in self?.pullFolder(id, manual: false) }
        }
        stream.start()
        watches[id] = stream
    }

    private func copy(_ file: DatasetFile, of dataset: Dataset, into folder: URL) throws {
        copyFiles(file, of: dataset, into: folder)
        try FolderSourceStore.write(file, to: folder)
    }

    @discardableResult
    private func copyFiles(_ file: DatasetFile, of dataset: Dataset, into folder: URL) -> Int {
        let cache = folders(for: dataset)
        return FolderSourceStore.mirror(DatasetFileEngine.pictures(in: file.rows(of: .items)), from: cache.images,
                                        to: folder.appendingPathComponent(FolderSourceStore.pictures, isDirectory: true))
            + FolderSourceStore.mirror(Self.documents(file), from: cache.attachments,
                                       to: folder.appendingPathComponent(FolderSourceStore.files, isDirectory: true))
    }

    private func missing(_ file: DatasetFile, of dataset: Dataset, in folder: URL) -> [String] {
        let cache = folders(for: dataset)
        return FolderSourceStore.missing(DatasetFileEngine.pictures(in: file.rows(of: .items)),
                                         in: folder.appendingPathComponent(FolderSourceStore.pictures, isDirectory: true), present: cache.images)
            + FolderSourceStore.missing(Self.documents(file), in: folder.appendingPathComponent(FolderSourceStore.files, isDirectory: true),
                                        present: cache.attachments)
    }

    private static func documents(_ file: DatasetFile) -> [String] {
        file.rows(of: .attachments).compactMap { $0["file"] }
    }

    private func stamp(_ id: String, folder: URL, rows: Int, fingerprint: String? = nil) {
        guard let dataset = datasets.first(where: { $0.id == id }) else { return }
        let sync = SourceSyncStore.folder(for: dataset, in: space.root)
        var checkpoint = SourceSyncStore.checkpoint(in: sync)
        let now = Date()
        checkpoint.lastPull = now
        checkpoint.rows = rows
        checkpoint.fingerprint = fingerprint ?? FolderSourceStore.fingerprint(folder)
        do { try SourceSyncStore.save(checkpoint, in: sync) } catch {
            fail(id, .pull, error, start: .now)
            return
        }
        status[id] = .idle(last: now)
    }

    private func fail(_ id: String, _ action: DataFlowAction, _ error: Error, start: ContinuousClock.Instant, read: Int = 0) {
        let failure = error as? SourceFailure ?? .unreadable(error.localizedDescription)
        status[id] = .failed(failure, at: Date())
        record(id, action, start: start, read: read, error: protocolTexts.format(failure.key, arguments: failure.arguments))
    }

    @discardableResult
    func record(_ id: String, _ action: DataFlowAction, connector: String = FolderSourceStore.kind, start: ContinuousClock.Instant,
                read: Int = 0, written: Int = 0, error: String? = nil, shadow: [DataFlowShadow]? = nil, undoes: String? = nil) -> DataFlowEntry {
        let name = datasets.first { $0.id == id }?.name ?? id
        let entry = DataFlowEntry(connector: connector, action: action.rawValue, thing: address(of: id), name: name, read: read, written: written,
                                  error: error, millis: DataFlowEntry.millis(since: start), shadow: shadow, undoes: undoes)
        DataFlowStore.shared.record(entry)
        return entry
    }
}
