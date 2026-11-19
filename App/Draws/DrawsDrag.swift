import Chrome
import Design
import Draws
import Stash
import SwiftUI

struct DrawsSpot: Hashable {
    let zone: Int
    let gap: Int
}

struct DrawsAim: Equatable {
    let spot: DrawsSpot
    let line: CGRect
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
}

struct DrawsLanding {
    let frame: CGRect
    let aim: (CGPoint) -> DrawsAim?
}

@MainActor
@Observable
final class DrawsDrag {
    private(set) var phase: DragStage.Phase = .idle
    private(set) var load: DrawsLoad?
    private(set) var choice: DragChoice<DrawsSpot> = .far
    private(set) var aim: DrawsAim?
    private(set) var size: CGSize = .zero
    private(set) var place: CGPoint = .zero
    private(set) var scale: CGFloat = 1
    private(set) var fading = false
    var removed: String?

    @ObservationIgnored var still = false
    @ObservationIgnored var tempo: DragTempo = .natural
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

    func lift(_ load: DrawsLoad, from frame: CGRect, pointer: CGPoint) -> Bool {
        guard phase == .idle, !held else { return false }
        self.load = load
        self.pointer = pointer
        size = frame.size
        grab = CGSize(width: pointer.x - frame.minX, height: pointer.y - frame.minY)
        home = frame.origin
        place = frame.origin
        scale = 1
        fading = false
        choice = .far
        aim = nil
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
        let next = landing.flatMap { landings[$0]?.aim(pointer) }
        if next != aim {
            withAnimation(animation(Tokens.Spring.near)) {
                aim = next
                choice = next.map { .target($0.spot) } ?? .far
            }
        }
        let origin = CGPoint(x: pointer.x - grab.width, y: pointer.y - grab.height)
        withAnimation(animation(Tokens.Spring.follow, paced: false)) { place = origin }
    }

    func drop(into draws: DrawsState) {
        guard phase == .floating, let load else { return }
        switch (choice, load) {
        case (.target(let spot), .cabinet(let cabinet)):
            draws.place(cabinet, zone: spot.zone, at: spot.gap)
            settle()
        case (.target(let spot), .placed(let zone, let index, _, _)):
            draws.transfer(zone: zone, at: index, to: spot.zone, gap: spot.gap)
            settle()
        case (_, .placed(let zone, let index, _, let name)) where !canvas.contains(pointer):
            draws.remove(zone: zone, at: index)
            removed = name
            settle()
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

    private func returnHome() {
        phase = .settling
        withAnimation(animation(Tokens.Spring.near)) {
            aim = nil
            choice = .far
        }
        finish(Tokens.Spring.drop) {
            place = home
            scale = 1
        }
    }

    private func settle() {
        phase = .settling
        let line = aim?.line
        withAnimation(animation(Tokens.Spring.near)) {
            aim = nil
            choice = .far
        }
        finish(Tokens.Spring.drop) {
            if let line { place = CGPoint(x: line.midX - size.width / 2, y: line.midY - size.height / 2) }
            scale = CGFloat(Tokens.Scale.dragOverTarget)
            fading = true
        }
    }

    private func end() {
        load = nil
        phase = .idle
        choice = .far
        aim = nil
        fading = false
        scale = 1
    }

    private func animation(_ spring: SpringMotion, paced: Bool = true) -> Animation? {
        guard !still else { return nil }
        let shaped = paced ? DragModel.paced(spring, tempo) : spring
        return .spring(response: shaped.response, dampingFraction: shaped.dampingFraction)
    }

    private func finish(_ spring: SpringMotion, _ change: () -> Void) {
        let ticket = serial
        guard let motion = animation(spring) else {
            change()
            return end()
        }
        let landed = { [weak self] in
            guard let self, self.serial == ticket, self.phase == .settling else { return }
            self.end()
        }
        withAnimation(motion, completionCriteria: .logicallyComplete, change) { landed() }
        let paced = DragModel.paced(spring, tempo)
        let deadline = Spring(response: paced.response, dampingRatio: paced.dampingFraction).settlingDuration * 2
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(deadline))
            landed()
        }
    }
}

struct DrawsDragLayer: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    let drag: DrawsDrag
    @State private var origin: CGPoint = .zero

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
            if let aim = drag.aim {
                Capsule()
                    .fill(appearance.color(\.ink))
                    .frame(width: CGFloat(Tokens.Size.dropLineWidth), height: aim.line.height)
                    .offset(x: aim.line.midX - CGFloat(Tokens.Size.dropLineWidth) / 2 - origin.x, y: aim.line.minY - origin.y)
                    .transition(.opacity)
            }
            if let load = drag.load {
                DrawsDragImage(draws: draws, load: load)
                    .frame(width: drag.size.width, height: drag.size.height)
                    .shadow(color: drag.phase == .floating ? appearance.color(\.dragImageShadow) : .clear,
                            radius: Tokens.Size.dragImageShadowBlur / 2, y: Tokens.Size.dragImageShadowOffset)
                    .scaleEffect(drag.scale)
                    .opacity(drag.fading ? 0 : 1)
                    .offset(x: drag.place.x - origin.x, y: drag.place.y - origin.y)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onGeometryChange(for: CGPoint.self) { $0.frame(in: .global).origin } action: { origin = $0 }
    }
}

struct DrawsDragImage: View {
    let draws: DrawsState
    let load: DrawsLoad

    var body: some View {
        PictureTile(figure: IsoFigure(faces: CabinetFigure.faces(figure)), title: Text(verbatim: load.name))
    }

    private var figure: [Face2D] {
        switch load {
        case .cabinet(let cabinet): draws.figure(cabinet)
        case .placed(_, _, let token, _): draws.figure(token: token)
        }
    }
}
