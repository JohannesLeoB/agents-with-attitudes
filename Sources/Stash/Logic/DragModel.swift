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

    public static func inOrder(_ values: [Double]) -> Bool {
        zip(values, values.dropFirst()).allSatisfy { $0 <= $1 }
    }

}
