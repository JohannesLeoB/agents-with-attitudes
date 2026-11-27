import Foundation
import Project

extension DrawsState {
    public func addZone() {
        change { $0.zones.append(Zone()) }
        selectZone(zones.count - 1)
    }

    public func removeZone(_ index: Int) {
        guard zones.count > 1, zones.indices.contains(index) else { return }
        change { $0.zones.remove(at: index) }
        selectZone(min(index, zones.count - 1))
    }

    public func acting<Result>(as origin: ValueOrigin, _ body: () -> Result) -> Result {
        let before = author
        author = origin
        defer { author = before }
        return body()
    }

    public func replaceSegments(_ text: String) {
        let author = author
        changeZone { zone in
            let before = zone.parsed
            zone.retype(text)
            for (index, segment) in zone.parsed.enumerated() where !before.indices.contains(index) || before[index].width != segment.width {
                zone.mark("width", author, at: index)
            }
        }
    }

    public func setWidth(_ width: Int, at index: Int) {
        guard width >= SegmentParser.segmentMinimum else { return }
        let author = author
        changeZone { zone in
            zone.segments = SegmentParser.replacingWidth(in: zone.segments, at: index, with: width)
            zone.mark("width", author, at: index)
        }
    }

    public func moveSegment(from source: Int, to target: Int) {
        reshape(Self.moving(from: source, to: target))
    }

    public func width(of cabinet: LibraryCabinet) -> Int {
        PlanEngine.width(cabinet, packs: packs) ?? selected?.width ?? setup.widths.first ?? 0
    }

    public func place(_ cabinet: LibraryCabinet, zone index: Int, at gap: Int) {
        if index != selectedZone { selectZone(index) }
        if let saved = saved(cabinet) {
            return reshape(Self.inserting(Piece(token: saved.token, fits: saved.fits, override: saved.override), at: gap))
        }
        insertSegment(width: width(of: cabinet), code: cabinet.code, at: gap)
    }

    public func move(zone index: Int, from source: Int, to gap: Int) {
        if index != selectedZone { selectZone(index) }
        moveSegment(from: source, to: gap > source ? gap - 1 : gap)
    }

    public func transfer(zone source: Int, at position: Int, to target: Int, gap: Int) {
        guard source != target else { return move(zone: source, from: position, to: gap) }
        let zones = zones
        guard zones.indices.contains(source), zones.indices.contains(target) else { return }
        let fits = zones[source].compartments(at: position)
        let override = zones[source].override(at: position)
        guard let token = token(zone: source, at: position) else { return }
        remove(zone: source, at: position)
        selectZone(target)
        reshape(Self.inserting(Piece(token: token, fits: fits, override: override), at: gap))
    }

    public func placing(_ cabinet: LibraryCabinet, zone index: Int, at gap: Int) -> (zone: Zone, index: Int)? {
        guard zones.indices.contains(index) else { return nil }
        if let saved = saved(cabinet) {
            return Self.reshaped(zones[index], Self.inserting(Piece(token: saved.token, fits: saved.fits, override: saved.override), at: gap))
        }
        guard let piece = Self.piece(width: width(of: cabinet), code: cabinet.code) else { return nil }
        return Self.reshaped(zones[index], Self.inserting(piece, at: gap))
    }

    public func transferring(zone source: Int, at position: Int, to target: Int, gap: Int) -> (zone: Zone, index: Int)? {
        let zones = zones
        guard zones.indices.contains(source), zones.indices.contains(target) else { return nil }
        guard source != target else {
            return Self.reshaped(zones[source], Self.moving(from: position, to: gap > position ? gap - 1 : gap)) ?? (zones[source], position)
        }
        guard let token = token(zone: source, at: position) else { return nil }
        let piece = Piece(token: token, fits: zones[source].compartments(at: position), override: zones[source].override(at: position))
        return Self.reshaped(zones[target], Self.inserting(piece, at: gap))
    }

    public func token(zone index: Int, at position: Int) -> String? {
        let zones = zones
        guard zones.indices.contains(index) else { return nil }
        let groups = SegmentParser.groups(zones[index].segments).groups
        return groups.indices.contains(position) ? groups[position] : nil
    }

    public func remove(zone index: Int, at position: Int) {
        if index != selectedZone { selectZone(index) }
        removeSegment(at: position)
    }

    public func cabinet(_ segment: Segment) -> LibraryCabinet? {
        segment.code.isEmpty ? nil : library().first { $0.code == segment.code }
    }

    public func insertSegment(width: Int, code: String, at index: Int, override: CabinetOverride = CabinetOverride()) {
        var marked = override
        marked.origin["width"] = author
        guard let piece = Self.piece(width: width, code: code, override: marked) else { return }
        reshape(Self.inserting(piece, at: index))
    }

    public func insertCabinet(beside index: Int, after: Bool) {
        guard let zone, zone.parsed.indices.contains(index) else { return }
        let segment = zone.parsed[index]
        let override = zone.override(at: index)
        let kind = PlanEngine.cabinet(zone, at: index, packs: packs, library: library())?.kind
        let start = kind.flatMap { packs.kitchen?.kinds[$0.rawValue]?.width }.map { Int($0.rounded()) }
        let width = cabinet(segment).flatMap { PlanEngine.width($0, packs: packs) } ?? start ?? segment.width
        insertSegment(width: width, code: segment.code, at: index + (after ? 1 : 0), override: CabinetOverride(kind: override.kind))
    }

    public func duplicateSegment(at index: Int) {
        reshape { pieces in
            guard pieces.indices.contains(index) else { return nil }
            pieces.insert(pieces[index], at: index + 1)
            return index + 1
        }
    }

    public func removeSegment(at index: Int) {
        reshape { pieces in
            guard pieces.indices.contains(index) else { return nil }
            pieces.remove(at: index)
            return max(0, min(index, pieces.count - 1))
        }
    }

    private struct Piece {
        var token: String
        var fits: [Compartment]
        var override: CabinetOverride
    }

    private static func piece(width: Int, code: String, override: CabinetOverride = CabinetOverride()) -> Piece? {
        width >= SegmentParser.segmentMinimum ? Piece(token: String(width) + CabinetWords.code(code), fits: [], override: override) : nil
    }

    private static func inserting(_ piece: Piece, at gap: Int) -> (inout [Piece]) -> Int? {
        { pieces in
            let at = min(max(gap, 0), pieces.count)
            pieces.insert(piece, at: at)
            return at
        }
    }

    private static func moving(from source: Int, to target: Int) -> (inout [Piece]) -> Int? {
        { pieces in
            guard pieces.indices.contains(source), source != target else { return nil }
            let destination = min(max(target, 0), pieces.count - 1)
            pieces.insert(pieces.remove(at: source), at: destination)
            return destination
        }
    }

    private static func reshaped(_ zone: Zone, _ edit: (inout [Piece]) -> Int?) -> (zone: Zone, index: Int)? {
        let parts = SegmentParser.groups(zone.segments)
        var pieces = parts.groups.enumerated().map { Piece(token: $1, fits: zone.compartments(at: $0), override: zone.override(at: $0)) }
        guard let chosen = edit(&pieces) else { return nil }
        var next = zone
        next.segments = SegmentParser.joined(lead: parts.lead, groups: pieces.map(\.token))
        next.compartments = Zone.trimmed(pieces.map(\.fits)) { $0.isEmpty }
        next.overrides = Zone.trimmed(pieces.map(\.override)) { $0.isEmpty }
        return (next, chosen)
    }

    private func reshape(_ edit: (inout [Piece]) -> Int?) {
        guard let zone, let result = Self.reshaped(zone, edit) else { return }
        changeZone {
            $0.segments = result.zone.segments
            $0.compartments = result.zone.compartments
            $0.overrides = result.zone.overrides
        }
        selectSegment(result.index)
    }

    public var override: CabinetOverride { zone?.override(at: selectedSegment) ?? CabinetOverride() }

    public func cabinet(at index: Int) -> Cabinet? {
        zone.flatMap { PlanEngine.cabinet($0, at: index, packs: packs, library: library()) }
    }

    public func box(at index: Int) -> Kitchen.Box? {
        guard let zone else { return nil }
        let boxes = PlanEngine.boxes(zone, packs: packs, library: library())
        return boxes.indices.contains(index) ? boxes[index] : nil
    }

    public func hinge(at index: Int) -> HingeSide? {
        guard let pack = packs.kitchen, let cabinet = cabinet(at: index) else { return nil }
        return PlanEngine.hinge(of: cabinet, pack: pack)
    }

    public func setType(_ kind: CabinetKind, at index: Int) {
        guard let zone, zone.parsed.indices.contains(index) else { return }
        let stock = PlanEngine.stock(zone.parsed[index], fits: [], height: nil, library: library(), pack: packs.kitchen).kind
        let author = author
        tailor(at: index, clearsFits: true) { override in
            override = CabinetOverride(kind: stock == kind ? nil : kind, origin: override.origin.filter { $0.key == "width" })
            if override.kind != nil { override.origin["kind"] = author }
        }
    }

    public func setSplit(_ split: Split, at index: Int) {
        tailor(at: index, clearsFits: true) { override in
            override.split = split
            override.hinge = nil
        }
    }

    public func setHinge(_ side: HingeSide, at index: Int) {
        tailor(at: index) { $0.hinge = side }
    }

    public func setHeight(_ height: Int?, at index: Int) {
        let author = author
        tailor(at: index, key: "height") { override in
            override.height = height.flatMap { $0 > 0 ? $0 : nil }
            override.origin["height"] = override.height == nil ? nil : author
        }
    }

    public func setDepth(_ depth: Int?, at index: Int) {
        let author = author
        tailor(at: index, key: "depth") { override in
            override.depth = depth.flatMap { $0 > 0 ? $0 : nil }
            override.origin["depth"] = override.depth == nil ? nil : author
        }
    }

    public func resetCabinet(at index: Int) {
        tailor(at: index, clearsFits: true) { $0 = CabinetOverride(origin: $0.origin.filter { $0.key == "width" }) }
    }

    private func tailor(at index: Int, key: String? = nil, clearsFits: Bool = false, _ edit: (inout CabinetOverride) -> Void) {
        guard zone?.parsed.indices.contains(index) == true else { return }
        changeZone(key: key.map { $0 + "." + String(index) }) { zone in
            while zone.overrides.count <= index { zone.overrides.append(CabinetOverride()) }
            edit(&zone.overrides[index])
            zone.overrides = Zone.trimmed(zone.overrides) { $0.isEmpty }
            if clearsFits, zone.compartments.indices.contains(index) {
                zone.compartments[index] = []
                zone.compartments = Zone.trimmed(zone.compartments) { $0.isEmpty }
            }
        }
        selectSegment(index)
    }

    public func addCompartment(_ kind: CompartmentKind) {
        fit { $0.append(Compartment(kind: kind)) }
    }

    public func removeCompartment(at position: Int) {
        fit { fits in
            guard fits.indices.contains(position) else { return }
            fits.remove(at: position)
        }
    }

    public func step(compartment position: Int, by delta: Int) {
        fit { fits in
            guard fits.indices.contains(position) else { return }
            fits[position].count = max(1, fits[position].count + delta)
        }
    }

    public func material(_ part: MaterialPart) -> MaterialOption? {
        setup.material(current?.material(part))
    }

    public var plinthLikeFront: Bool { current?.plinthLikeFront ?? true }

    public func choose(_ part: MaterialPart, material id: String?) {
        change { variant in
            if part == .plinth { variant.plinthLikeFront = false }
            variant.materials[part.rawValue] = id
        }
    }

    public func followFront() {
        change { variant in
            variant.plinthLikeFront = true
            variant.materials[MaterialPart.plinth.rawValue] = nil
        }
    }

    public func setRoom(_ kind: RoomKind) {
        change { $0.room.kind = kind }
    }

    public func takeRoom(_ measure: RoomMeasure, _ value: Double) {
        change { variant in
            variant.room.kind = .free
            variant.room[measure] = Int(value.rounded())
            variant.room.origin[measure.rawValue] = .sketch
        }
    }

    public func set(_ measure: RoomMeasure, _ value: Int?) {
        let author = author
        change(key: "room." + measure.rawValue) { variant in
            variant.room[measure] = value
            variant.room.origin[measure.rawValue] = value == nil ? nil : author
        }
    }

    public func usePhoto(_ url: URL) {
        keep(url) { [weak self] stored in self?.show(photo: stored) }
    }

    public func useUnderlay(_ url: URL) {
        keep(url) { [weak self] stored in self?.change { $0.sketch.underlay = SketchUnderlay(path: stored) } }
    }

    public func findUnderlay(_ url: URL) {
        keep(url) { [weak self] stored in
            self?.change { variant in
                if variant.sketch.underlay == nil { variant.sketch.underlay = SketchUnderlay(path: stored) }
                variant.sketch.underlay?.path = stored
            }
        }
    }

    func keep(_ url: URL, then use: @escaping @MainActor (String) -> Void) {
        if let inside = relative(url) { return use(inside) }
        guard let project, let port = port() else { return use(url.standardizedFileURL.path) }
        Task { [weak self] in
            do {
                let placed = try await port.place(url, as: .presentation, in: project)
                guard let self, self.projectID == project.id else { return }
                use(self.relative(placed) ?? placed.standardizedFileURL.path)
            } catch {
                guard let self, self.projectID == project.id else { return }
                self.failure = .folder(error as? ProjectFailure ?? .unwritable)
            }
        }
    }

    private func relative(_ url: URL) -> String? {
        let path = url.standardizedFileURL.path
        guard let base = projectFolder.map({ $0.standardizedFileURL.path + "/" }), path.hasPrefix(base) else { return nil }
        return String(path.dropFirst(base.count))
    }

    private func show(photo stored: String) {
        change { variant in
            variant.room.kind = .photo
            variant.room.photo = stored
        }
    }

    public var hasFolder: Bool { port() != nil }

    public var canFile: Bool { project != nil && hasFolder }

    public func startFiling(_ url: URL, of variant: Variant) {
        guard !filing else { return }
        filing = true
        Task {
            await file(url, of: variant)
            filing = false
        }
    }

    @discardableResult
    public func file(_ url: URL, of variant: Variant) async -> URL? {
        guard let project, let port = port() else { return nil }
        filing = true
        defer { filing = false }
        let look = (style: style, layout: layout)
        do {
            let placed = try await port.place(url, as: .presentation, in: project)
            filed = FiledPlan(variant: variant, style: look.style, layout: look.layout, url: placed, label: [rolePath, placed.lastPathComponent].compactMap { $0 }.joined(separator: "/"))
            return placed
        } catch {
            failure = .folder(error as? ProjectFailure ?? .unwritable)
            return nil
        }
    }

    private func fit(_ edit: (inout [Compartment]) -> Void) {
        let index = selectedSegment
        guard selected != nil else { return }
        changeZone { zone in
            while zone.compartments.count <= index { zone.compartments.append([]) }
            edit(&zone.compartments[index])
            zone.compartments = Zone.trimmed(zone.compartments) { $0.isEmpty }
            if zone.overrides.indices.contains(index) {
                zone.overrides[index].split = nil
                zone.overrides = Zone.trimmed(zone.overrides) { $0.isEmpty }
            }
        }
    }
}
