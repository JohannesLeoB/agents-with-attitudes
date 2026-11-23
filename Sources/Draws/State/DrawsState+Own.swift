import Foundation

extension DrawsState {
    static let ownPrefix = "own/"

    /// The user's own cabinets as library entries, sorted into the groups of the library.
    public var ownCabinets: [LibraryCabinet] {
        own.cabinets.map { saved in
            let segment = SegmentParser.parse(saved.token).first
            return LibraryCabinet(id: Self.ownPrefix + saved.id, name: saved.name, code: segment?.code ?? "", groupName: "",
                                  mount: saved.mount, width: segment?.width, height: saved.override.height, depth: saved.override.depth,
                                  fronts: [], appliance: "", library: "")
        }
    }

    public func isOwn(_ cabinet: LibraryCabinet) -> Bool { cabinet.id.hasPrefix(Self.ownPrefix) }

    func saved(_ cabinet: LibraryCabinet) -> SavedCabinet? {
        guard isOwn(cabinet) else { return nil }
        let id = String(cabinet.id.dropFirst(Self.ownPrefix.count))
        return own.cabinets.first { $0.id == id }
    }

    /// Keeps the chosen cabinet with every setting under a name; with an existing id it replaces that one.
    @discardableResult
    public func keepCabinet(named name: String, replacing id: String? = nil) -> Bool {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, let zone, let token = token(zone: selectedZone, at: selectedSegment) else { return false }
        let kind = PlanEngine.cabinet(zone, at: selectedSegment, packs: packs, library: library())?.kind ?? .base
        var saved = SavedCabinet(name: clean, token: token, fits: zone.compartments(at: selectedSegment), override: zone.override(at: selectedSegment),
                                 mount: Self.mount(kind))
        if let id, let index = own.cabinets.firstIndex(where: { $0.id == id }) {
            saved.id = id
            saved.name = own.cabinets[index].name
            own.cabinets[index] = saved
        } else {
            own.cabinets.append(saved)
        }
        storeOwn()
        return true
    }

    public func renameOwn(_ cabinet: LibraryCabinet, to name: String) {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, let saved = saved(cabinet), let index = own.cabinets.firstIndex(where: { $0.id == saved.id }) else { return }
        own.cabinets[index].name = clean
        storeOwn()
    }

    public func replaceOwn(_ cabinet: LibraryCabinet) {
        guard let saved = saved(cabinet) else { return }
        keepCabinet(named: saved.name, replacing: saved.id)
    }

    public func removeOwn(_ cabinet: LibraryCabinet) {
        guard let saved = saved(cabinet) else { return }
        let before = own
        own.cabinets.removeAll { $0.id == saved.id }
        storeOwn()
        undoManager?.registerUndo(withTarget: self) { state in
            state.own = before
            state.storeOwn()
        }
    }

    /// Adds a material by its name; the name is also its id, so plans and sheets show it without a lookup.
    public func addMaterial(named name: String, for part: MaterialPart? = nil) {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        if !materials.contains(where: { $0.id == clean || $0.name == clean }) {
            own.materials.append(MaterialOption(id: clean, name: clean))
            storeOwn()
        }
        if let part { choose(part, material: materials.first { $0.name == clean }?.id ?? clean) }
    }

    /// Materials to choose from: the setup's, then the user's own.
    public var materials: [MaterialOption] { setup.materials + own.materials }

    func storeOwn() {
        guard let ownFile, let data = try? JSONEncoder().encode(own) else { return }
        try? FileManager.default.createDirectory(at: ownFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: ownFile, options: .atomic)
    }

    static func mount(_ kind: CabinetKind) -> CabinetMount {
        switch kind {
        case .tall: .tall
        case .wall, .cornerWall: .wall
        case .top: .stack
        case .base, .cornerBase, .open, .housing: .floor
        }
    }
}
