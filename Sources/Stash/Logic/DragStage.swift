import Design
import Observation
import SwiftUI

@MainActor
@Observable
public final class DragStage {
    public enum Phase { case idle, floating, settling }

    public private(set) var phase: Phase = .idle
    public private(set) var item: Item?
    public private(set) var size: CGSize = .zero
    public private(set) var choice: DragChoice<DragTarget> = .far
    public private(set) var place: CGPoint = .zero
    public private(set) var scale: CGFloat = 1
    public private(set) var fading = false

    @ObservationIgnored public var still = false
    @ObservationIgnored public var tempo: DragTempo = .natural
    @ObservationIgnored public var grid = TileGrid() { didSet { refollowSoon() } }
    @ObservationIgnored public var gridOrigin: CGPoint = .zero { didSet { refollowSoon() } }
    @ObservationIgnored public var gridBounds: CGRect = .null
    @ObservationIgnored public var scrollSpan = ScrollSpan()
    @ObservationIgnored public var targets: [DragTarget: CGRect] = [:] { didSet { refollowSoon() } }
    @ObservationIgnored public var leadingFrame: CGRect = .null { didSet { refollowSoon() } }
    @ObservationIgnored public var leadingVisibleWidth = CGFloat.infinity { didSet { refollowSoon() } }
    @ObservationIgnored public private(set) var heldUntilRelease = false
    @ObservationIgnored public private(set) var pointer: CGPoint = .zero
    @ObservationIgnored private var refollowPending = false
    @ObservationIgnored private var grab: CGSize = .zero
    @ObservationIgnored private var home = 0
    @ObservationIgnored private var serial = 0

    public var lifted: Int? { item?.position }

    public func opacity(of position: Int) -> Double {
        guard position == lifted else { return 1 }
        return phase == .floating && choice.slot != nil ? Tokens.Opacity.dragSource : 0
    }

    public func animation(_ spring: SpringMotion, paced: Bool = true) -> Animation? {
        guard !still else { return nil }
        let shaped = paced ? DragModel.paced(spring, tempo) : spring
        return .spring(response: shaped.response, dampingFraction: shaped.dampingFraction)
    }

    public func lift(_ item: Item, at index: Int, pointer: CGPoint) -> Bool {
        guard phase == .idle, !heldUntilRelease, let frame = landing(index) else { return false }
        let origin = frame.origin
        self.item = item
        self.pointer = pointer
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

    public func follow(_ pointer: CGPoint) {
        guard phase == .floating, !heldUntilRelease else { return }
        self.pointer = pointer
        let origin = CGPoint(x: pointer.x - grab.width, y: pointer.y - grab.height)
        let center = CGPoint(x: origin.x + size.width / 2 - gridOrigin.x, y: origin.y + size.height / 2 - gridOrigin.y)
        let reach = DragReach.standard
        let anchors = grid.slots(near: center, within: max(reach.slotEnter, reach.slotExit))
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

    public func landing(_ slot: Int) -> CGRect? {
        grid.frame(of: slot).map { $0.offsetBy(dx: gridOrigin.x, dy: gridOrigin.y) }
    }

    public var edgeScrollSpeed: CGFloat {
        guard phase == .floating, !heldUntilRelease else { return 0 }
        return DragModel.edgeScrollSpeed(at: pointer, in: gridBounds, band: CGFloat(Tokens.Size.edgeScrollBand),
                                         top: CGFloat(Tokens.Size.edgeScrollSpeed))
    }

    public func settle(at slot: Int) {
        guard phase == .floating else { return }
        if choice != .slot(slot) { withAnimation(animation(Tokens.Spring.near)) { choice = .slot(slot) } }
        guard let frame = landing(slot) else { return end() }
        phase = .settling
        finish(Tokens.Spring.drop) {
            place = frame.origin
            scale = 1
        }
    }

    public func returnHome() {
        settle(at: home)
    }

    public func cancel() {
        guard phase == .floating else { return }
        heldUntilRelease = true
        returnHome()
    }

    public func vanish(into target: DragTarget) {
        guard phase == .floating, let frame = targets[target] else { return returnHome() }
        phase = .settling
        withAnimation(animation(Tokens.Spring.near)) { choice = .slot(home) }
        finish(Tokens.Spring.drop, fadeIn: true) {
            place = CGPoint(x: frame.midX - size.width / 2, y: frame.midY - size.height / 2)
            scale = CGFloat(Tokens.Scale.dragOverTarget)
            fading = true
        }
    }

    public func release() {
        heldUntilRelease = false
    }

    public func lost(_ position: Int) {
        guard position == lifted, phase == .floating else { return }
        returnHome()
        release()
    }

    public func end() {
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

    private var leadingShown: CGRect {
        guard !leadingFrame.isNull else { return .infinite }
        return CGRect(x: leadingFrame.minX, y: leadingFrame.minY,
                      width: min(leadingFrame.width, max(0, leadingVisibleWidth)), height: leadingFrame.height)
    }

    private func reachableTargets(from pointer: CGPoint) -> [(target: DragTarget, frame: CGRect)] {
        guard !gridBounds.contains(pointer) else { return [] }
        let shown = leadingShown
        return targets.compactMap { target, frame in
            let visible = frame.intersection(shown)
            return visible.isEmpty ? nil : (target: target, frame: visible)
        }
    }

    private func refollowSoon() {
        guard phase == .floating, !heldUntilRelease, !refollowPending else { return }
        refollowPending = true
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.refollowPending = false
            self.follow(self.pointer)
        }
    }
}

extension Animation {
    public static func spring(_ motion: SpringMotion) -> Animation {
        .spring(response: motion.response, dampingFraction: motion.dampingFraction)
    }
}
