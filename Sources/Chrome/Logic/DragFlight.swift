import Design
import Observation
import SwiftUI

/// The flight of one dragged load: it lifts from its frame, follows the pointer, and settles or vanishes before it ends.
/// Each area owns what the load aims at; the flight owns how it moves.
@MainActor
@Observable
public final class DragFlight<Load: Equatable, Target: Hashable> {
    public private(set) var phase: DragPhase = .idle
    public private(set) var load: Load?
    public private(set) var choice: DragChoice<Target> = .far
    public private(set) var size: CGSize = .zero
    public private(set) var place: CGPoint = .zero
    public private(set) var scale: CGFloat = 1
    public private(set) var fading = false

    @ObservationIgnored public var appearance = Appearance(dark: false, still: false)
    @ObservationIgnored public private(set) var heldUntilRelease = false
    @ObservationIgnored public private(set) var pointer: CGPoint = .zero
    @ObservationIgnored private var grab: CGSize = .zero
    @ObservationIgnored private var serial = 0

    public init() {}

    public func animation(_ spring: SpringMotion, paced: Bool = true) -> Animation? {
        paced ? appearance.spring(spring) : appearance.motion(.spring(spring))
    }

    public func lift(_ load: Load, from frame: CGRect, pointer: CGPoint, choice: DragChoice<Target> = .far) -> Bool {
        guard phase == .idle, !heldUntilRelease else { return false }
        self.load = load
        self.pointer = pointer
        size = frame.size
        grab = CGSize(width: pointer.x - frame.minX, height: pointer.y - frame.minY)
        place = frame.origin
        scale = 1
        fading = false
        self.choice = choice
        phase = .floating
        serial += 1
        withAnimation(animation(Tokens.Spring.lift)) { scale = CGFloat(Tokens.Scale.dragLift) }
        return true
    }

    /// Takes the pointer and returns where the load's corner sits under it.
    public func track(_ pointer: CGPoint) -> CGPoint {
        self.pointer = pointer
        return CGPoint(x: pointer.x - grab.width, y: pointer.y - grab.height)
    }

    public func choose(_ next: DragChoice<Target>) {
        if next != choice { withAnimation(animation(Tokens.Spring.near)) { choice = next } }
    }

    public func move(to aim: CGPoint, scale lift: CGFloat? = nil) {
        withAnimation(animation(Tokens.Spring.follow, paced: false)) { place = aim }
        if let lift, lift != scale { withAnimation(animation(Tokens.Spring.lift)) { scale = lift } }
    }

    public func settle(at origin: CGPoint, size landing: CGSize? = nil) {
        phase = .settling
        finish(Tokens.Spring.drop) {
            place = origin
            if let landing { size = landing }
            scale = 1
        }
    }

    public func vanish(into frame: CGRect?) {
        phase = .settling
        finish(Tokens.Spring.drop, fadeIn: true) {
            if let frame { place = CGPoint(x: frame.midX - size.width / 2, y: frame.midY - size.height / 2) }
            scale = CGFloat(Tokens.Scale.dragOverTarget)
            fading = true
        }
    }

    /// Holds a floating load until the pointer lets go; the caller then sends it home.
    public func hold() -> Bool {
        guard phase == .floating else { return false }
        heldUntilRelease = true
        return true
    }

    public func release() {
        heldUntilRelease = false
    }

    public func end() {
        load = nil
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
    }
}
