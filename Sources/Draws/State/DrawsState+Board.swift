import Foundation

extension DrawsState {
    public var board: Board { current?.board ?? Board() }

    public var boardGeometry: BoardGeometry { BoardGeometry(setup.board) }

    /// The page on show; nil is the title page.
    public var shownPage: BoardPage? {
        guard let boardPage else { return nil }
        return board.pages.first { $0.id == boardPage }
    }

    public func pageNumber(_ id: String) -> Int {
        (board.pages.firstIndex { $0.id == id } ?? 0) + 2
    }

    public func editBoard(key: String? = nil, _ edit: (inout Board) -> Void) {
        change(key: key.map { "board." + $0 }) { edit(&$0.board) }
    }

    public func addPage(columns: Int) {
        let page = BoardPage(heading: setup.board.headings.first ?? "", topic: setup.board.topics.first ?? "", columns: columns)
        let after = boardPage.flatMap { id in board.pages.firstIndex { $0.id == id } }
        editBoard { board in
            board.pages.insert(page, at: after.map { $0 + 1 } ?? board.pages.count)
        }
        boardPage = page.id
        selection = nil
    }

    public func removePage(_ id: String) {
        let index = board.pages.firstIndex { $0.id == id }
        editBoard { $0.pages.removeAll { $0.id == id } }
        guard boardPage == id else { return }
        let pages = board.pages
        boardPage = index.flatMap { pages.indices.contains($0) ? pages[$0].id : pages.last?.id }
    }

    public func movePage(_ id: String, by step: Int) {
        editBoard { board in
            guard let index = board.pages.firstIndex(where: { $0.id == id }), board.pages.indices.contains(index + step) else { return }
            board.pages.swapAt(index, index + step)
        }
    }

    public func editPage(_ id: String, key: String? = nil, _ edit: (inout BoardPage) -> Void) {
        editBoard(key: key.map { $0 + "." + id }) { board in
            guard let index = board.pages.firstIndex(where: { $0.id == id }) else { return }
            edit(&board.pages[index])
        }
    }

    public func editPiece(_ id: String, key: String? = nil, _ edit: (inout BoardPiece) -> Void) {
        editBoard(key: key.map { $0 + "." + id }) { board in
            for page in board.pages.indices {
                guard let index = board.pages[page].pieces.firstIndex(where: { $0.id == id }) else { continue }
                edit(&board.pages[page].pieces[index])
            }
        }
    }

    public func removePiece(_ id: String) {
        editBoard { board in
            for page in board.pages.indices { board.pages[page].pieces.removeAll { $0.id == id } }
        }
        if selection == id { selection = nil }
    }

    public func raisePiece(_ id: String) {
        guard let page = shownPage, let top = page.pieces.map(\.order).max() else { return }
        editPiece(id) { $0.order = top + 1 }
    }

    /// Lays pictures onto the shown page, opening a collage page first when only the title page is shown.
    public func addPictures(_ urls: [URL], lines: (URL) -> [String] = { _ in [] }) {
        guard !urls.isEmpty else { return }
        if shownPage == nil { addPage(columns: 0) }
        guard let pageID = boardPage else { return }
        for url in urls {
            let caption = lines(url)
            keep(url) { [weak self] stored in
                guard let self else { return }
                let geometry = self.boardGeometry
                self.editPage(pageID) { page in
                    let start = geometry.cascade(page.pieces.count)
                    page.pieces.append(BoardPiece(path: stored, lines: caption, x: start.x, y: start.y, width: geometry.setup.pieceWidth,
                                                  order: (page.pieces.map(\.order).max() ?? 0) + 1))
                }
            }
        }
    }

    public func load(_ path: String) async -> Data? {
        await withCheckedContinuation { done in
            _ = fetch(path) { done.resume(returning: $0) }
        }
    }
}
