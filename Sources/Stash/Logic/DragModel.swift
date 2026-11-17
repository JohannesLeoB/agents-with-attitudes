import CoreGraphics
import Core
import Design
import Foundation

public struct DragHit<State> {
    public let state: State
    public let index: Int
    public let distance: CGFloat
}

public enum DragChoice<Target: Hashable>: Hashable {
    case far
    case slot(Int)
    case target(Target)

    public var slot: Int? {
        if case .slot(let index) = self { return index }
        return nil
    }

    public var target: Target? {
        if case .target(let target) = self { return target }
        return nil
    }
}

public struct DragReach: Equatable, Sendable {
    public var targetEnter: CGFloat
    public var targetExit: CGFloat
    public var slotEnter: CGFloat
    public var slotExit: CGFloat
    public var stickiness: CGFloat

    public static let standard = DragReach(targetEnter: CGFloat(Tokens.Size.dropEnter), targetExit: CGFloat(Tokens.Size.dropExit),
                                    slotEnter: CGFloat(Tokens.Size.reorderReachEnter), slotExit: CGFloat(Tokens.Size.reorderReachExit),
                                    stickiness: CGFloat(Tokens.Size.reorderStickiness))
}

public enum DragTempo {
    case natural, brisk

    public init(_ gait: Gait) {
        switch gait {
        case .playful: self = .natural
        case .sober: self = .brisk
        }
    }

    public var factor: Double {
        switch self {
        case .natural: 1
        case .brisk: Tokens.Ratio.tempoBrisk
        }
    }
}

extension DragModel {
    public static func choose<Target: Hashable>(pointer: CGPoint, center: CGPoint, slots: [(slot: Int, anchor: CGPoint)],
                                         targets: [(target: Target, frame: CGRect)], previous: DragChoice<Target>,
                                         reach: DragReach = .standard) -> DragChoice<Target> {
        if let target = target(under: pointer, among: targets, previous: previous.target, reach: reach) { return .target(target) }
        guard let slot = slot(near: center, among: slots, previous: previous.slot, reach: reach) else { return .far }
        return .slot(slot)
    }

    public static func target<Target: Hashable>(under pointer: CGPoint, among targets: [(target: Target, frame: CGRect)],
                                         previous: Target?, reach: DragReach) -> Target? {
        if let previous, let held = targets.first(where: { $0.target == previous }),
           held.frame.insetBy(dx: -reach.targetExit, dy: -reach.targetExit).contains(pointer),
           !targets.contains(where: { $0.target != previous && $0.frame.contains(pointer) }) {
            return previous
        }
        return closestRect(targets.map { (state: $0.target, frame: $0.frame) }, to: pointer, snapRadius: reach.targetEnter)?.state
    }

    public static func slot(near center: CGPoint, among slots: [(slot: Int, anchor: CGPoint)], previous: Int?, reach: DragReach) -> Int? {
        guard var best = closest(slots.map { (state: $0.slot, anchor: $0.anchor) }, to: center) else { return nil }
        if let previous, let held = slots.first(where: { $0.slot == previous }) {
            let distance = hypot(held.anchor.x - center.x, held.anchor.y - center.y)
            if distance - reach.stickiness < best.distance { best = DragHit(state: previous, index: best.index, distance: distance) }
        }
        return best.distance < (previous == nil ? reach.slotEnter : reach.slotExit) ? best.state : nil
    }

    public static func moving<ID: Equatable>(_ id: ID, in list: [ID], to slot: Int) -> [ID] {
        var rest = list.filter { $0 != id }
        guard rest.count < list.count else { return list }
        rest.insert(id, at: min(max(slot, 0), rest.count))
        return rest
    }

    public static func placing<ID: Hashable>(_ visible: [ID], into full: [ID]) -> [ID] {
        let shown = Set(visible)
        var next = visible.filter(Set(full).contains).makeIterator()
        return full.map { shown.contains($0) ? next.next() ?? $0 : $0 }
    }

    public static func paced(_ spring: SpringMotion, _ tempo: DragTempo) -> SpringMotion {
        SpringMotion(response: spring.response * tempo.factor, dampingFraction: spring.dampingFraction)
    }
}

public enum DragModel {
    public static func closest<State>(_ candidates: [(state: State, anchor: CGPoint)], to pointer: CGPoint, snapRadius: CGFloat? = nil) -> DragHit<State>? {
        var best: DragHit<State>?
        for (index, candidate) in candidates.enumerated() {
            let distance = hypot(candidate.anchor.x - pointer.x, candidate.anchor.y - pointer.y)
            if let snapRadius, distance > snapRadius { continue }
            if best == nil || distance < best!.distance { best = DragHit(state: candidate.state, index: index, distance: distance) }
        }
        return best
    }

    public static func closestRect<State>(_ targets: [(state: State, frame: CGRect)], to pointer: CGPoint, snapRadius: CGFloat = 0) -> DragHit<State>? {
        var best: DragHit<State>?
        for (index, target) in targets.enumerated() {
            let dx = max(target.frame.minX - pointer.x, 0, pointer.x - target.frame.maxX)
            let dy = max(target.frame.minY - pointer.y, 0, pointer.y - target.frame.maxY)
            let distance = hypot(dx, dy)
            if distance > snapRadius { continue }
            if best == nil || distance < best!.distance { best = DragHit(state: target.state, index: index, distance: distance) }
        }
        return best
    }

    public static func isFar<State>(_ hit: DragHit<State>?, gap: CGFloat) -> Bool {
        guard let hit else { return true }
        return hit.distance > gap
    }

    public static func inOrder(_ values: [Double]) -> Bool {
        zip(values, values.dropFirst()).allSatisfy { $0 <= $1 }
    }

    public static func elasticOut(_ t: Double) -> Double {
        let x = min(max(t, 0), 1)
        if x == 0 || x == 1 { return x }
        let c4 = (2 * Double.pi) / 3
        return pow(2, -10 * x) * sin((x * 10 - 0.75) * c4) + 1
    }

    public static func cubicOut(_ t: Double) -> Double {
        let x = min(max(t, 0), 1)
        return 1 - pow(1 - x, 3)
    }
}

public enum ScrubModel {
    public static func delta(dx: CGFloat, pixelsPerStep: CGFloat = 6, curve: Double = 1.35) -> Int {
        guard pixelsPerStep > 0 else { return 0 }
        let steps = abs(Double(dx)) / Double(pixelsPerStep)
        guard steps >= 1 else { return 0 }
        let scaled = Int(pow(steps, curve).rounded(.down))
        return dx < 0 ? -scaled : scaled
    }

    public static func constrained(_ delta: Int, current: Int, lower: Int = 0, upper: Int = 1_000_000) -> Int {
        min(max(current + delta, lower), upper) - current
    }
}

public struct RangeTrack: Equatable {
    public var width: CGFloat
    public var maximum: Int
    public var step: Int = 1

    public init(width: CGFloat, maximum: Int, step: Int = 1) {
        self.width = width
        self.maximum = maximum
        self.step = step
    }

    public func value(at x: CGFloat) -> Int {
        guard width > 0, maximum > 0 else { return 0 }
        let raw = Double(min(max(x, 0), width) / width) * Double(maximum)
        let snapped = (raw / Double(step)).rounded() * Double(step)
        return min(max(Int(snapped), 0), maximum)
    }

    public func position(of value: Int) -> CGFloat {
        guard maximum > 0 else { return 0 }
        return CGFloat(min(max(value, 0), maximum)) / CGFloat(maximum) * width
    }

    public static func step(for scale: Int) -> Int {
        scale > Tokens.Count.rangeFineLimit ? Tokens.Count.rangeCoarseStep : 1
    }

    public static func scale(minimum: Int, target: Int, quantity: Int) -> Int {
        let top = max(minimum, target, quantity)
        let padded = Int((Double(top) * 1.25).rounded(.up))
        let rounded = padded <= 20 ? 20 : ((padded + 9) / 10) * 10
        return max(rounded, 20)
    }
}

public struct StockRange: Equatable {
    public enum Handle { case minimum, target }

    public var minimum: Int
    public var target: Int

    public init(minimum: Int, target: Int) {
        self.minimum = minimum
        self.target = target
    }

    public func moving(_ handle: Handle, to value: Int) -> StockRange {
        let clamped = max(value, 0)
        switch handle {
        case .minimum:
            let low = min(clamped, max(target, 0))
            let result = StockRange(minimum: low, target: max(target, low))
            return target == 0 ? StockRange(minimum: clamped, target: 0) : result
        case .target:
            return StockRange(minimum: minimum, target: clamped == 0 ? 0 : max(clamped, minimum))
        }
    }

    public var isOrdered: Bool { target == 0 || DragModel.inOrder([Double(minimum), Double(target)]) }
}
