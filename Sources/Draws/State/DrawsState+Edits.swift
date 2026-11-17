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

    public func replaceSegments(_ text: String) {
        changeZone { $0.segments = text }
    }

    public func setWidth(_ width: Int) {
        let index = selectedSegment
        changeZone { $0.segments = SegmentParser.replacingWidth(in: $0.segments, at: index, with: width) }
    }

    public func setWidth(_ width: Int, at index: Int) {
        changeZone { $0.segments = SegmentParser.replacingWidth(in: $0.segments, at: index, with: width) }
    }

    public func moveSegment(from source: Int, to target: Int) {
        reshape { groups, fits in
            guard groups.indices.contains(source), source != target else { return nil }
            let destination = min(max(target, 0), groups.count - 1)
            groups.insert(groups.remove(at: source), at: destination)
            fits.insert(fits.remove(at: source), at: destination)
            return destination
        }
    }

    public func width(of cabinet: LibraryCabinet) -> Int {
        PlanEngine.width(cabinet, packs: packs) ?? selected?.width ?? setup.widths.first ?? 0
    }

    public func place(_ cabinet: LibraryCabinet, zone index: Int, at gap: Int) {
        if index != selectedZone { selectZone(index) }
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
        guard let token = token(zone: source, at: position) else { return }
        remove(zone: source, at: position)
        selectZone(target)
        reshape { groups, compartments in
            let at = min(max(gap, 0), groups.count)
            groups.insert(token, at: at)
            compartments.insert(fits, at: at)
            return at
        }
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

    public func insertSegment(width: Int, code: String, at index: Int) {
        guard width > 0 else { return }
        reshape { groups, fits in
            let target = min(max(index, 0), groups.count)
            groups.insert(String(width) + CabinetWords.code(code), at: target)
            fits.insert([], at: target)
            return target
        }
    }

    public func duplicateSegment(at index: Int) {
        reshape { groups, fits in
            guard groups.indices.contains(index) else { return nil }
            groups.insert(groups[index], at: index + 1)
            fits.insert(fits[index], at: index + 1)
            return index + 1
        }
    }

    public func removeSegment(at index: Int) {
        reshape { groups, fits in
            guard groups.indices.contains(index) else { return nil }
            groups.remove(at: index)
            fits.remove(at: index)
            return max(0, min(index, groups.count - 1))
        }
    }

    private func reshape(_ edit: (inout [String], inout [[Compartment]]) -> Int?) {
        guard let zone else { return }
        let parts = SegmentParser.groups(zone.segments)
        var groups = parts.groups
        var fits = groups.indices.map { zone.compartments(at: $0) }
        guard let chosen = edit(&groups, &fits) else { return }
        changeZone {
            $0.segments = SegmentParser.joined(lead: parts.lead, groups: groups)
            $0.compartments = fits
        }
        selectSegment(chosen)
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

    public func set(_ measure: RoomMeasure, _ value: Int?) {
        change(key: "room." + measure.rawValue) { $0.room[measure] = value }
    }

    public func usePhoto(_ url: URL) {
        let path = url.standardizedFileURL.path
        let base = projectFolder.map { $0.standardizedFileURL.path + "/" }
        let stored = base.flatMap { path.hasPrefix($0) ? String(path.dropFirst($0.count)) : nil } ?? path
        change { variant in
            variant.room.kind = .photo
            variant.room.photo = stored
        }
    }

    public var canFile: Bool { project != nil && port() != nil }

    @discardableResult
    public func file(_ url: URL, of variant: Variant) async -> URL? {
        guard let project, let port = port() else { return nil }
        do {
            let placed = try await port.place(url, as: .presentation, in: project)
            filed = FiledPlan(variant: variant, url: placed, label: [rolePath, placed.lastPathComponent].compactMap { $0 }.joined(separator: "/"))
            return placed
        } catch {
            failure = error as? ProjectFailure ?? .unwritable
            return nil
        }
    }

    private func fit(_ edit: (inout [Compartment]) -> Void) {
        let index = selectedSegment
        guard selected != nil else { return }
        changeZone { zone in
            while zone.compartments.count <= index { zone.compartments.append([]) }
            edit(&zone.compartments[index])
            while zone.compartments.last?.isEmpty == true { zone.compartments.removeLast() }
        }
    }
}
