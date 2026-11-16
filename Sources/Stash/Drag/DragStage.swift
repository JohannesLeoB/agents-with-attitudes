import Design
import Observation
import SwiftUI

enum DragTarget: Hashable {
    case drop(DropTarget)
    case group(String)

    var drop: DropTarget? {
        if case .drop(let target) = self { return target }
        return nil
    }
}

@MainActor
@Observable
final class DragStage {
    enum Phase { case idle, floating, settling }

    private(set) var phase: Phase = .idle
    private(set) var item: Item?
    private(set) var size: CGSize = .zero
    private(set) var choice: DragChoice<DragTarget> = .far
    private(set) var place: CGPoint = .zero
    private(set) var scale: CGFloat = 1
    private(set) var fading = false

    @ObservationIgnored var still = false
    @ObservationIgnored var tempo: DragTempo = .natural
    @ObservationIgnored var slots: [Int: CGRect] = [:]
    @ObservationIgnored var gridOrigin: CGPoint = .zero
    @ObservationIgnored var gridBounds: CGRect = .null
    @ObservationIgnored var targets: [DragTarget: CGRect] = [:]
    @ObservationIgnored var leadingBounds: CGRect = .null
    @ObservationIgnored private(set) var heldUntilRelease = false
    @ObservationIgnored private var grab: CGSize = .zero
    @ObservationIgnored private var home = 0
    @ObservationIgnored private var serial = 0

    var lifted: Int? { item?.position }

    func opacity(of position: Int) -> Double {
        guard position == lifted else { return 1 }
        return phase == .floating && choice.slot != nil ? Tokens.Opacity.dragGhost : 0
    }

    func animation(_ spring: SpringMotion, paced: Bool = true) -> Animation? {
        guard !still else { return nil }
        let shaped = paced ? DragModel.paced(spring, tempo) : spring
        return .spring(response: shaped.response, dampingFraction: shaped.dampingFraction)
    }

    func lift(_ item: Item, at index: Int, pointer: CGPoint) -> Bool {
        guard phase == .idle, !heldUntilRelease, let frame = slots[index] else { return false }
        let origin = CGPoint(x: frame.minX + gridOrigin.x, y: frame.minY + gridOrigin.y)
        self.item = item
        size = frame.size
        grab = CGSize(width: pointer.x - origin.x, height: pointer.y - origin.y)
        home = index
        place = origin
        scale = 1
        fading = false
        choice = .slot(index)
        phase = .floating
        serial += 1
        withAnimation(animation(Tokens.Spring.lift)) { scale = CGFloat(Tokens.Scale.dragLift) }
        return true
    }

    func follow(_ pointer: CGPoint, count: Int) {
        guard phase == .floating, !heldUntilRelease else { return }
        let origin = CGPoint(x: pointer.x - grab.width, y: pointer.y - grab.height)
        let center = CGPoint(x: origin.x + size.width / 2 - gridOrigin.x, y: origin.y + size.height / 2 - gridOrigin.y)
        let anchors = slots.filter { $0.key < count }.map { (slot: $0.key, anchor: CGPoint(x: $0.value.midX, y: $0.value.midY)) }
        let next = DragModel.choose(pointer: pointer, center: center, slots: anchors, targets: reachableTargets(from: pointer), previous: choice)
        if next != choice { withAnimation(animation(Tokens.Spring.near)) { choice = next } }
        var aim = origin
        var lift = CGFloat(Tokens.Scale.dragLift)
        if let target = next.target, target.drop != nil, let frame = targets[target] {
            let tether = CGFloat(Tokens.Ratio.dragTether)
            aim.x += (frame.midX - origin.x - size.width / 2) * tether
            aim.y += (frame.midY - origin.y - size.height / 2) * tether
            lift = CGFloat(Tokens.Scale.dragOverTarget)
        }
        withAnimation(animation(Tokens.Spring.follow, paced: false)) { place = aim }
        if lift != scale { withAnimation(animation(Tokens.Spring.lift)) { scale = lift } }
    }

    func landing(_ slot: Int) -> CGRect? {
        slots[slot].map { $0.offsetBy(dx: gridOrigin.x, dy: gridOrigin.y) }
    }

    func settle(at slot: Int) {
        guard phase == .floating else { return }
        if choice != .slot(slot) { withAnimation(animation(Tokens.Spring.near)) { choice = .slot(slot) } }
        guard let frame = landing(slot) else { return end() }
        phase = .settling
        finish(Tokens.Spring.drop) {
            place = frame.origin
            scale = 1
        }
    }

    func returnHome() {
        settle(at: home)
    }

    func cancel() {
        guard phase == .floating else { return }
        heldUntilRelease = true
        returnHome()
    }

    func vanish(into target: DragTarget) {
        guard phase == .floating, let frame = targets[target] else { return returnHome() }
        phase = .settling
        withAnimation(animation(Tokens.Spring.near)) { choice = .slot(home) }
        finish(Tokens.Spring.drop, fadeIn: true) {
            place = CGPoint(x: frame.midX - size.width / 2, y: frame.midY - size.height / 2)
            scale = CGFloat(Tokens.Scale.dragOverTarget)
            fading = true
        }
    }

    func release() {
        heldUntilRelease = false
    }

    func lost(_ position: Int) {
        guard position == lifted, phase == .floating else { return }
        returnHome()
        release()
    }

    func end() {
        item = nil
        phase = .idle
        choice = .far
        fading = false
        scale = 1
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
        let paced = DragModel.paced(spring, tempo)
        let deadline = Spring(response: paced.response, dampingRatio: paced.dampingFraction).settlingDuration * 2
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(deadline))
            landed()
        }
    }

    private func reachableTargets(from pointer: CGPoint) -> [(target: DragTarget, frame: CGRect)] {
        guard !gridBounds.contains(pointer) else { return [] }
        return targets.compactMap { target, frame in
            let visible = leadingBounds.isNull ? frame : frame.intersection(leadingBounds)
            return visible.isEmpty ? nil : (target: target, frame: visible)
        }
    }
}

extension Animation {
    static func spring(_ motion: SpringMotion) -> Animation {
        .spring(response: motion.response, dampingFraction: motion.dampingFraction)
    }
}
