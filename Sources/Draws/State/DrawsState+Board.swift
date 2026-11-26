import Core
import Foundation

extension DrawsState {
    public var board: Board { current?.board ?? Board() }

    public var boardGeometry: BoardGeometry { geometry(of: shownPage) }

    public func geometry(of page: BoardPage?) -> BoardGeometry {
        BoardGeometry(boardSetup, master: master(of: page))
    }

    public func master(of page: BoardPage?) -> Master? {
        let board = boardSetup
        guard let page else { return board.resolved(board.cover) }
        return board.resolved(page.master) ?? board.resolved(board.pageMasters.first?.id)
    }

    public func placeholders(for page: BoardPage?, company: String) -> [String: String] {
        let board = self.board
        let date = board.date ?? Date()
        let locale = Format.locale(of: .main)
        return ["room": board.room, "client": board.client, "footer": board.footerCode, "number": board.number,
                "project": project?.title ?? "",
                "date": date.formatted(.dateTime.day(.twoDigits).month(.twoDigits).year().locale(locale)),
                "dateLong": date.formatted(.dateTime.day().month(.wide).year().locale(locale)),
                "company": company, "year": String(Calendar.current.component(.year, from: date)),
                "page": page.map { String(pageNumber($0.id)) } ?? "", "heading": page?.heading ?? "", "topic": page?.topic ?? ""]
    }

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

    public func addPage(master id: String? = nil) {
        let master = boardSetup.master(id) ?? boardSetup.pageMasters.first
        let page = BoardPage(master: master?.id ?? "", heading: master?.heading ?? "", topic: master?.topic ?? "", columns: master?.columns ?? 0)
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

    public func addPictures(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        if shownPage == nil { addPage() }
        guard let pageID = boardPage else { return }
        for url in urls {
            keep(url) { [weak self] stored in
                guard let self else { return }
                let geometry = self.geometry(of: self.board.pages.first { $0.id == pageID })
                self.editPage(pageID) { Self.lay(stored, lines: [], on: &$0, geometry: geometry) }
            }
        }
    }

    static func lay(_ path: String, lines: [String], source: String = "", on page: inout BoardPage, geometry: BoardGeometry) {
        let start = geometry.cascade(page.pieces.count)
        page.pieces.append(BoardPiece(path: path, lines: lines, x: start.x, y: start.y, width: geometry.setup.pieceWidth,
                                      order: (page.pieces.map(\.order).max() ?? 0) + 1, source: source))
    }

    public func load(_ path: String) async -> Data? {
        await withCheckedContinuation { done in
            _ = fetch(path) { done.resume(returning: $0) }
        }
    }
}

extension DrawsState {
    public static let writable = ["room", "client", "footer", "number", "heading", "topic", "date"]

    public static let placeholderKeys = ["room", "client", "heading", "topic", "project", "number", "footer", "date", "dateLong", "company", "year", "page"]

    public func writableKeys(of field: MasterField) -> [String] {
        var keys: [String] = []
        var rest = Substring(field.text)
        while let open = rest.firstIndex(of: "{"), let close = rest[open...].firstIndex(of: "}") {
            let key = String(rest[rest.index(after: open)..<close])
            if Self.writable.contains(key), !keys.contains(key) { keys.append(key) }
            rest = rest[rest.index(after: close)...]
        }
        return keys
    }

    public func text(_ key: String, on page: BoardPage?) -> String {
        switch key {
        case "room": board.room
        case "client": board.client
        case "footer": board.footer
        case "number": board.number
        case "heading": page?.heading ?? ""
        case "topic": page?.topic ?? ""
        case "date": placeholders(for: page, company: "")["date"] ?? ""
        default: ""
        }
    }

    public func write(_ values: [String: String], on page: BoardPage?) {
        editBoard { board in
            for (key, value) in values {
                switch key {
                case "room": board.room = value
                case "client": board.client = value
                case "footer": board.footer = value
                case "number": board.number = value
                case "date": board.date = Self.day(value) ?? board.date
                default: break
                }
            }
            guard let id = page?.id, let index = board.pages.firstIndex(where: { $0.id == id }) else { return }
            if let heading = values["heading"] { board.pages[index].heading = heading }
            if let topic = values["topic"] { board.pages[index].topic = topic }
        }
    }
}

extension DrawsState {
    static func day(_ text: String) -> Date? {
        let parts = text.split { !$0.isNumber }.compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        let year = parts[2] < 100 ? 2000 + parts[2] : parts[2]
        return Calendar.current.date(from: DateComponents(year: year, month: parts[1], day: parts[0]))
    }
}
