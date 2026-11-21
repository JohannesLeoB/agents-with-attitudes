import Chrome
import Design
import Draws
import SwiftUI

struct DrawsSpot: Hashable {
    let zone: Int
    let gap: Int
}

enum DrawsLoad: Equatable {
    case cabinet(LibraryCabinet)
    case placed(zone: Int, index: Int, token: String, name: String)

    var name: String {
        switch self {
        case .cabinet(let cabinet): cabinet.name
        case .placed(_, _, _, let name): name
        }
    }

    func source(in zone: Int) -> Int? {
        guard case .placed(let from, let index, _, _) = self, from == zone else { return nil }
        return index
    }
}

struct DrawsLanding {
    let frame: CGRect
    let aim: (CGPoint) -> DrawsSpot?
    let hole: () -> CGRect?
}

struct DrawsShown {
    let zone: Zone
    let hole: Int?
}

@MainActor
@Observable
final class DrawsDrag {
    let flight = DragFlight<DrawsLoad, DrawsSpot>()
    private(set) var front = false
    private(set) var landed: (zone: Int, index: Int)?
    private(set) var homing = false
    var removed: String?

    @ObservationIgnored var landings: [String: DrawsLanding] = [:]
    @ObservationIgnored var canvas: CGRect = .null
    @ObservationIgnored var tile = CGSize(width: Tokens.Size.pictureGridMinimum, height: Tokens.Size.pictureGridMinimum)
    @ObservationIgnored private var home: CGPoint = .zero
    @ObservationIgnored private var landing: String?

    var phase: DragPhase { flight.phase }
    var load: DrawsLoad? { flight.load }

    var appearance: Appearance {
        get { flight.appearance }
        set { flight.appearance = newValue }
    }

    func lifted(_ load: DrawsLoad) -> Bool {
        phase != .idle && self.load == load
    }

    func shown(zone index: Int, in draws: DrawsState) -> DrawsShown? {
        guard let load, draws.zones.indices.contains(index) else { return nil }
        let committed = draws.zones[index]
        let source = load.source(in: index).map { DrawsShown(zone: committed, hole: $0) }
        switch phase {
        case .idle:
            return nil
        case .settling:
            if let landed { return landed.zone == index ? DrawsShown(zone: committed, hole: landed.index) : nil }
            return homing ? source : nil
        case .floating:
            if let spot = flight.choice.target, spot.zone == index, let result = Self.result(load, at: spot, in: draws) {
                return DrawsShown(zone: result.zone, hole: result.index)
            }
            return source
        }
    }

    func lift(_ load: DrawsLoad, from frame: CGRect, pointer: CGPoint, front: Bool = false) -> Bool {
        guard flight.lift(load, from: frame, pointer: pointer) else { return false }
        self.front = front
        home = frame.origin
        landed = nil
        homing = false
        landing = nil
        return true
    }

    func lift(_ load: DrawsLoad, at pointer: CGPoint) -> Bool {
        lift(load, from: CGRect(x: pointer.x - tile.width / 2, y: pointer.y - tile.height / 2, width: tile.width, height: tile.height), pointer: pointer)
    }

    func follow(_ pointer: CGPoint) {
        guard phase == .floating else { return }
        let origin = flight.track(pointer)
        let frames = landings.map { (target: $0.key, frame: $0.value.frame) }
        landing = DragModel.target(under: pointer, among: frames, previous: landing, reach: .standard)
        flight.choose(landing.flatMap { landings[$0]?.aim(pointer) }.map { .target($0) } ?? .far)
        flight.move(to: origin)
    }

    func drop(into draws: DrawsState) {
        guard phase == .floating, let load else { return }
        let hole = landing.flatMap { landings[$0]?.hole() }
        switch (flight.choice, load) {
        case (.target(let spot), _):
            let index = Self.result(load, at: spot, in: draws)?.index
            switch load {
            case .cabinet(let cabinet): draws.place(cabinet, zone: spot.zone, at: spot.gap)
            case .placed(let zone, let position, _, _): draws.transfer(zone: zone, at: position, to: spot.zone, gap: spot.gap)
            }
            land(index.map { (zone: spot.zone, index: $0) }, in: hole)
        case (_, .placed(let zone, let index, _, let name)) where !canvas.contains(flight.pointer):
            draws.remove(zone: zone, at: index)
            removed = name
            flight.vanish(into: nil)
        default:
            returnHome()
        }
    }

    func cancel() {
        guard flight.hold() else { return }
        returnHome()
    }

    func release() {
        flight.release()
    }

    private static func result(_ load: DrawsLoad, at spot: DrawsSpot, in draws: DrawsState) -> (zone: Zone, index: Int)? {
        switch load {
        case .cabinet(let cabinet): draws.placing(cabinet, zone: spot.zone, at: spot.gap)
        case .placed(let zone, let index, _, _): draws.transferring(zone: zone, at: index, to: spot.zone, gap: spot.gap)
        }
    }

    private func returnHome() {
        homing = true
        flight.choose(.far)
        flight.settle(at: home)
    }

    private func land(_ spot: (zone: Int, index: Int)?, in hole: CGRect?) {
        landed = spot
        guard front, let hole, !hole.isNull else { return flight.vanish(into: hole.flatMap { $0.isNull ? nil : $0 }) }
        flight.settle(at: hole.origin, size: hole.size)
    }
}

struct DrawsDragLayer: View {
    let draws: DrawsState
    let drag: DrawsDrag

    var body: some View {
        DragLayer(flight: drag.flight) { DrawsDragImage(draws: draws, load: $0, front: drag.front) }
    }
}

struct DrawsDragImage: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    let load: DrawsLoad
    let front: Bool

    var body: some View {
        if front, case .placed(let zone, let index, _, let name) = load, draws.zones.indices.contains(zone) {
            SegmentTile(face: DrawsText.face(draws.zones[zone], at: index, draws), label: Text(verbatim: name), help: Text(verbatim: name),
                        selected: true) {}
        } else {
            PictureTile(figure: IsoFigure(faces: CabinetFigure.faces(figure)), title: Text(verbatim: load.name))
        }
    }

    private var figure: [Face2D] {
        switch load {
        case .cabinet(let cabinet): draws.figure(cabinet)
        case .placed(_, _, let token, _): draws.figure(token: token)
        }
    }
}
