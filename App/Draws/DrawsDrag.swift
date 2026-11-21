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
    private(set) var phase: DragPhase = .idle
    private(set) var load: DrawsLoad?
    private(set) var front = false
    private(set) var choice: DragChoice<DrawsSpot> = .far
    private(set) var size: CGSize = .zero
    private(set) var place: CGPoint = .zero
    private(set) var scale: CGFloat = 1
    private(set) var fading = false
    private(set) var landed: (zone: Int, index: Int)?
    private(set) var homing = false
    var removed: String?

    @ObservationIgnored var appearance = Appearance(dark: false, still: false)
    @ObservationIgnored var landings: [String: DrawsLanding] = [:]
    @ObservationIgnored var canvas: CGRect = .null
    @ObservationIgnored var tile = CGSize(width: Tokens.Size.pictureGridMinimum, height: Tokens.Size.pictureGridMinimum)
    @ObservationIgnored private var pointer: CGPoint = .zero
    @ObservationIgnored private var grab: CGSize = .zero
    @ObservationIgnored private var home: CGPoint = .zero
    @ObservationIgnored private var landing: String?
    @ObservationIgnored private var serial = 0
    @ObservationIgnored private var held = false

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
            if let spot = choice.target, spot.zone == index, let result = Self.result(load, at: spot, in: draws) {
                return DrawsShown(zone: result.zone, hole: result.index)
            }
            return source
        }
    }

    func lift(_ load: DrawsLoad, from frame: CGRect, pointer: CGPoint, front: Bool = false) -> Bool {
        guard phase == .idle, !held else { return false }
        self.load = load
        self.front = front
        self.pointer = pointer
        size = frame.size
        grab = CGSize(width: pointer.x - frame.minX, height: pointer.y - frame.minY)
        home = frame.origin
        place = frame.origin
        scale = 1
        fading = false
        choice = .far
        landed = nil
        homing = false
        landing = nil
        phase = .floating
        serial += 1
        withAnimation(animation(Tokens.Spring.lift)) { scale = CGFloat(Tokens.Scale.dragLift) }
        return true
    }

    func lift(_ load: DrawsLoad, at pointer: CGPoint) -> Bool {
        lift(load, from: CGRect(x: pointer.x - tile.width / 2, y: pointer.y - tile.height / 2, width: tile.width, height: tile.height), pointer: pointer)
    }

    func follow(_ pointer: CGPoint) {
        guard phase == .floating else { return }
        self.pointer = pointer
        let frames = landings.map { (target: $0.key, frame: $0.value.frame) }
        landing = DragModel.target(under: pointer, among: frames, previous: landing, reach: .standard)
        let next: DragChoice<DrawsSpot> = landing.flatMap { landings[$0]?.aim(pointer) }.map { .target($0) } ?? .far
        if next != choice { withAnimation(animation(Tokens.Spring.near)) { choice = next } }
        let origin = CGPoint(x: pointer.x - grab.width, y: pointer.y - grab.height)
        withAnimation(animation(Tokens.Spring.follow, paced: false)) { place = origin }
    }

    func drop(into draws: DrawsState) {
        guard phase == .floating, let load else { return }
        let hole = landing.flatMap { landings[$0]?.hole() }
        switch (choice, load) {
        case (.target(let spot), _):
            let index = Self.result(load, at: spot, in: draws)?.index
            switch load {
            case .cabinet(let cabinet): draws.place(cabinet, zone: spot.zone, at: spot.gap)
            case .placed(let zone, let position, _, _): draws.transfer(zone: zone, at: position, to: spot.zone, gap: spot.gap)
            }
            land(index.map { (zone: spot.zone, index: $0) }, in: hole)
        case (_, .placed(let zone, let index, _, let name)) where !canvas.contains(pointer):
            draws.remove(zone: zone, at: index)
            removed = name
            vanish(in: nil)
        default:
            returnHome()
        }
    }

    func cancel() {
        guard phase == .floating else { return }
        held = true
        returnHome()
    }

    func release() {
        held = false
    }

    private static func result(_ load: DrawsLoad, at spot: DrawsSpot, in draws: DrawsState) -> (zone: Zone, index: Int)? {
        switch load {
        case .cabinet(let cabinet): draws.placing(cabinet, zone: spot.zone, at: spot.gap)
        case .placed(let zone, let index, _, _): draws.transferring(zone: zone, at: index, to: spot.zone, gap: spot.gap)
        }
    }

    private func returnHome() {
        phase = .settling
        homing = true
        withAnimation(animation(Tokens.Spring.near)) { choice = .far }
        finish(Tokens.Spring.drop) {
            place = home
            scale = 1
        }
    }

    private func land(_ spot: (zone: Int, index: Int)?, in hole: CGRect?) {
        landed = spot
        guard front, let hole, !hole.isNull else { return vanish(in: hole) }
        phase = .settling
        finish(Tokens.Spring.drop) {
            place = hole.origin
            size = hole.size
            scale = 1
        }
    }

    private func vanish(in hole: CGRect?) {
        phase = .settling
        let target = hole.flatMap { $0.isNull ? nil : $0 }
        finish(Tokens.Spring.drop, fadeIn: true) {
            if let target { place = CGPoint(x: target.midX - size.width / 2, y: target.midY - size.height / 2) }
            scale = CGFloat(Tokens.Scale.dragOverTarget)
            fading = true
        }
    }

    private func end() {
        load = nil
        phase = .idle
        choice = .far
        landed = nil
        homing = false
        fading = false
        scale = 1
    }

    private func animation(_ spring: SpringMotion, paced: Bool = true) -> Animation? {
        paced ? appearance.spring(spring) : appearance.motion(.spring(spring))
    }

    private func finish(_ spring: SpringMotion, fadeIn: Bool = false, _ change: () -> Void) {
        let ticket = serial
        guard let motion = animation(spring) else {
            change()
            return end()
        }
        let landed = { [weak self] in
            guard let self, self.serial == ticket, self.phase == .settling else { return }
            if fadeIn {
                withAnimation(self.animation(Tokens.Spring.near)) { self.end() }
            } else {
                self.end()
            }
        }
        withAnimation(motion, completionCriteria: .logicallyComplete, change) { landed() }
        let paced = appearance.paced(spring)
        let deadline = Spring(response: paced.response, dampingRatio: paced.dampingFraction).settlingDuration * 2
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(deadline))
            landed()
        }
    }
}

struct DrawsDragLayer: View {
    let draws: DrawsState
    let drag: DrawsDrag

    var body: some View {
        DragLayer(size: drag.size, place: drag.place, scale: drag.scale, fading: drag.fading, floating: drag.phase == .floating,
                  load: drag.load.map { DrawsDragImage(draws: draws, load: $0, front: drag.front) })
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
