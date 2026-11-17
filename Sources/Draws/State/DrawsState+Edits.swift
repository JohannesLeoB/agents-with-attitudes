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

    public func rename(zone index: Int, to name: String) {
        change { edition in
            guard edition.zones.indices.contains(index) else { return }
            edition.zones[index].name = name
        }
    }

    public func setWidth(_ width: Int) {
        let index = selectedSegment
        changeZone { $0.segments = SegmentParser.replacingWidth(in: $0.segments, at: index, with: width) }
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
        change { edition in
            if part == .plinth { edition.plinthLikeFront = false }
            edition.materials[part.rawValue] = id
        }
    }

    public func followFront() {
        change { edition in
            edition.plinthLikeFront = true
            edition.materials[MaterialPart.plinth.rawValue] = nil
        }
    }

    public func setRoom(_ kind: RoomKind) {
        change { $0.room.kind = kind }
    }

    public func set(_ measure: RoomMeasure, _ value: Int?) {
        change { $0.room[measure] = value }
    }

    public func usePhoto(_ url: URL) {
        let path = url.standardizedFileURL.path
        let base = projectFolder.map { $0.standardizedFileURL.path + "/" }
        let stored = base.flatMap { path.hasPrefix($0) ? String(path.dropFirst($0.count)) : nil } ?? path
        change { edition in
            edition.room.kind = .photo
            edition.room.photo = stored
        }
    }

    public var canFile: Bool { project != nil && port() != nil }

    @discardableResult
    public func file(_ url: URL) async -> Bool {
        guard let project, let port = port() else { return false }
        do {
            let placed = try await port.place(url, as: .presentation, in: project)
            filed = [rolePath, placed.lastPathComponent].compactMap { $0 }.joined(separator: "/")
            return true
        } catch {
            failure = error as? ProjectFailure ?? .unwritable
            return false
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
