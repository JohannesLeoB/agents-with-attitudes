import Chrome
import Design
import SwiftUI

@MainActor
public final class DragStage {
    public let flight = DragFlight<Item, DragTarget>()

    public var grid = TileGrid() { didSet { refollowSoon() } }
    public var gridOrigin: CGPoint = .zero { didSet { refollowSoon() } }
    public var gridBounds: CGRect = .null
    public var scrollSpan = ScrollSpan()
    public var targets: [DragTarget: CGRect] = [:] { didSet { refollowSoon() } }
    public var leadingFrame: CGRect = .null { didSet { refollowSoon() } }
    public var leadingVisibleWidth = CGFloat.infinity { didSet { refollowSoon() } }
    private var refollowPending = false
    private var home = 0

    public var phase: DragPhase { flight.phase }
    public var choice: DragChoice<DragTarget> { flight.choice }
    public var lifted: Int? { flight.load?.position }

    public var appearance: Appearance {
        get { flight.appearance }
        set { flight.appearance = newValue }
    }

    public func opacity(of position: Int) -> Double {
        guard position == lifted else { return 1 }
        return phase == .floating && choice.slot != nil ? Tokens.Opacity.dragSource : 0
    }

    public func lift(_ item: Item, at index: Int, pointer: CGPoint) -> Bool {
        guard let frame = landing(index), flight.lift(item, from: frame, pointer: pointer, choice: .slot(index)) else { return false }
        home = index
        return true
    }

    public func follow(_ pointer: CGPoint) {
        guard phase == .floating, !flight.heldUntilRelease else { return }
        let origin = flight.track(pointer)
        let size = flight.size
        let center = CGPoint(x: origin.x + size.width / 2 - gridOrigin.x, y: origin.y + size.height / 2 - gridOrigin.y)
        let reach = DragReach.standard
        let anchors = grid.slots(near: center, within: max(reach.slotEnter, reach.slotExit))
        let next = DragModel.choose(pointer: pointer, center: center, slots: anchors, targets: reachableTargets(from: pointer), previous: choice)
        flight.choose(next)
        var aim = origin
        var lift = CGFloat(Tokens.Scale.dragLift)
        if let target = next.target, target.drop != nil, let frame = targets[target] {
            let tether = CGFloat(Tokens.Ratio.dragTether)
            aim.x += (frame.midX - origin.x - size.width / 2) * tether
            aim.y += (frame.midY - origin.y - size.height / 2) * tether
            lift = CGFloat(Tokens.Scale.dragOverTarget)
        }
        flight.move(to: aim, scale: lift)
    }

    public func landing(_ slot: Int) -> CGRect? {
        grid.frame(of: slot).map { $0.offsetBy(dx: gridOrigin.x, dy: gridOrigin.y) }
    }

    public var edgeScrollSpeed: CGFloat {
        guard phase == .floating, !flight.heldUntilRelease else { return 0 }
        return DragModel.edgeScrollSpeed(at: flight.pointer, in: gridBounds, band: CGFloat(Tokens.Size.edgeScrollBand),
                                         top: CGFloat(Tokens.Size.edgeScrollSpeed))
    }

    public func settle(at slot: Int) {
        guard phase == .floating else { return }
        flight.choose(.slot(slot))
        guard let frame = landing(slot) else { return end() }
        flight.settle(at: frame.origin)
    }

    public func returnHome() {
        settle(at: home)
    }

    public func cancel() {
        guard flight.hold() else { return }
        returnHome()
    }

    public func vanish(into target: DragTarget) {
        guard phase == .floating, let frame = targets[target] else { return returnHome() }
        flight.choose(.slot(home))
        flight.vanish(into: frame)
    }

    public func release() {
        flight.release()
    }

    public func lost(_ position: Int) {
        guard position == lifted, phase == .floating else { return }
        returnHome()
        release()
    }

    public func end() {
        flight.end()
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
        guard phase == .floating, !flight.heldUntilRelease, !refollowPending else { return }
        refollowPending = true
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.refollowPending = false
            self.follow(self.flight.pointer)
        }
    }
}
