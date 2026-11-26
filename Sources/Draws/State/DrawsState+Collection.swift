import Foundation

extension DrawsState {
    @discardableResult
    public func collect(_ url: URL, roles: [String: String], origin: String, source: String) -> String {
        let lines = boardSetup.captionLines.map { MasterText.fill($0, roles) ?? "" }
        let collected = BoardCollected(path: url.standardizedFileURL.path, lines: lines, origin: origin, source: source)
        editBoard { $0.collection.append(collected) }
        return collected.id
    }

    public func placeCollected(_ id: String) {
        guard let picked = board.collection.first(where: { $0.id == id }) else { return }
        if shownPage == nil { addPage() }
        guard let pageID = boardPage else { return }
        let geometry = geometry(of: shownPage)
        editBoard { board in
            guard let index = board.pages.firstIndex(where: { $0.id == pageID }) else { return }
            board.collection.removeAll { $0.id == id }
            Self.lay(picked.path, lines: picked.lines, source: picked.source, on: &board.pages[index], geometry: geometry)
        }
    }

    public func removeCollected(_ id: String) {
        removeCollected([id])
    }

    public func removeCollected(_ ids: Set<String>) {
        editBoard { $0.collection.removeAll { ids.contains($0.id) } }
    }

    public func collectedURL(_ picked: BoardCollected) -> URL? {
        if picked.path.hasPrefix("/") { return URL(fileURLWithPath: picked.path) }
        return projectFolder?.appending(path: picked.path)
    }

    public func dropPictures(_ urls: [URL]) {
        var loose: [URL] = []
        for url in urls {
            let path = url.standardizedFileURL.path
            if let picked = board.collection.first(where: { collectedURL($0)?.standardizedFileURL.path == path }) {
                placeCollected(picked.id)
            } else {
                loose.append(url)
            }
        }
        addPictures(loose)
    }
}
