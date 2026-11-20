import Core
import Foundation

extension DatasetShelf {
    public var currentMedia: MediaFolderState? { media(of: currentID) }

    public func media(of id: String) -> MediaFolderState? {
        if let known = media[id] { return known }
        guard let folder = datasets.first(where: { $0.id == id })?.folder else { return nil }
        let state = MediaFolderState(id: id, folder: folder)
        state.renewed = { [weak self] bookmark in self?.update(id) { $0.folder?.bookmark = bookmark } }
        media[id] = state
        state.open()
        return state
    }

    public func openedMedia(of id: String) -> MediaFolderState? { media[id] }

    @discardableResult
    public func connect(folder url: URL) throws -> Dataset {
        if let listFailure { throw listFailure }
        let bookmark = try FolderBookmarkStore.bookmark(for: url)
        let base = url.lastPathComponent
        let taken = Set(datasets.map(\.name))
        let name = taken.contains(base) ? DatasetStore.freeName(base, existing: datasets) : base
        var dataset = DatasetStore.next(name: name, existing: datasets)
        dataset.folder = DatasetFolder(bookmark: bookmark, path: url.path)
        try store.save(datasets + [dataset])
        datasets.append(dataset)
        choose(dataset.id)
        return dataset
    }

    public func reconnect(_ id: String, folder url: URL) {
        guard let bookmark = try? FolderBookmarkStore.bookmark(for: url),
              let old = datasets.first(where: { $0.id == id })?.folder else { return }
        let next = DatasetFolder(bookmark: bookmark, path: url.path, sidecar: old.sidecar)
        update(id) { $0.folder = next }
        media[id]?.reconnect(next)
    }

    public func setSidecar(_ id: String, _ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains(MediaListEngine.separator) else { return }
        update(id) { $0.folder?.sidecar = trimmed }
        media[id]?.rename(sidecar: trimmed)
    }
}
