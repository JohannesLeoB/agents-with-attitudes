import Foundation

extension DrawsState {
    /// File in the company templates folder that keeps the masters the company edited.
    public static let mastersFile = "Moodboard-Musterseiten.json"

    /// The moodboard setup with the company's own masters, when it has edited any.
    public var boardSetup: BoardSetup {
        var board = setup.board
        if let ownMasters { board.masters = ownMasters }
        return board
    }

    /// Placeholder text shown in a master while it is edited, so the field reads as what it will hold.
    public func sample(_ field: MasterField, name: (String) -> String) -> String {
        var result = ""
        var rest = Substring(field.text)
        while let open = rest.firstIndex(of: "{"), let close = rest[open...].firstIndex(of: "}") {
            result += rest[..<open]
            result += "‹" + name(String(rest[rest.index(after: open)..<close])) + "›"
            rest = rest[rest.index(after: close)...]
        }
        return result + rest
    }

    public var editedMaster: Master? {
        editingMaster.flatMap { id in boardSetup.masters.first { $0.id == id } }
    }

    /// The company templates folder when chosen, else the app's own store.
    var mastersURL: URL? {
        templatesFolder()?.appendingPathComponent(Self.mastersFile) ?? mastersFallback
    }

    /// Reads the company's masters, if any were edited.
    public func loadMasters() {
        guard let url = mastersURL,
              let data = try? Data(contentsOf: url),
              let masters = try? JSONDecoder().decode([Master].self, from: data), !masters.isEmpty else { return }
        ownMasters = masters
    }

    public func editMaster(_ id: String, key: String? = nil, _ edit: (inout Master) -> Void) {
        var masters = boardSetup.masters
        guard let index = masters.firstIndex(where: { $0.id == id }) else { return }
        edit(&masters[index])
        setMasters(masters, key: key.map { "master." + $0 + "." + id })
    }

    public func editField(_ id: String, key: String? = nil, _ edit: (inout MasterField) -> Void) {
        guard let master = editingMaster else { return }
        editMaster(master, key: key.map { $0 + "." + id }) { master in
            guard let index = master.fields.firstIndex(where: { $0.id == id }) else { return }
            edit(&master.fields[index])
        }
    }

    /// New text field at the top left of the master's picture area, or of the page.
    public func addField() {
        guard let master = editingMaster else { return }
        let area = boardSetup.resolved(master)?.area
        let field = MasterField(text: "{room}", x: area?.x ?? 0, y: area?.y ?? 0, width: (area?.width ?? boardSetup.width) / 3, size: boardSetup.captionSize)
        editMaster(master) { $0.fields.append(field) }
        selection = field.id
    }

    public func removeField(_ id: String) {
        guard let master = editingMaster else { return }
        editMaster(master) { $0.fields.removeAll { $0.id == id } }
        if selection == id { selection = nil }
    }

    private func setMasters(_ masters: [Master], key: String?) {
        let before = ownMasters
        guard masters != boardSetup.masters else { return }
        ownMasters = masters
        storeMasters()
        remember(key) { state in
            state.ownMasters = before
            state.storeMasters()
        }
    }

    private func storeMasters() {
        guard let url = mastersURL else { return }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        guard let data = try? encoder.encode(boardSetup.masters) else { return }
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: url, options: .atomic)
        } catch {
            failure = .plan("draws.failure.masters")
        }
    }
}
